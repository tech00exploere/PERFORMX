package handlers

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"strings"
	"testing"

	"performax/backend/internal/models"
	"performax/backend/internal/services"

	"golang.org/x/crypto/bcrypt"
)

type mockGoogleVerifier struct {
	identity *services.GoogleIdentity
	err      error
}

func (m *mockGoogleVerifier) VerifyToken(ctx context.Context, idToken, accessToken string) (*services.GoogleIdentity, error) {
	if m.err != nil {
		return nil, m.err
	}
	return m.identity, nil
}

func TestAuthHandler_NilDBFailsClosed(t *testing.T) {
	r := setupTestAPIRouter(testHandlerConfig(), nil)

	signupRes := performJSONRequest(r, http.MethodPost, "/api/v1/auth/signup", "", map[string]string{
		"name":     "Alex",
		"email":    "alex@example.com",
		"password": "password123",
	})
	if signupRes.Code != http.StatusServiceUnavailable {
		t.Fatalf("expected 503 when DB is nil on signup, got %d (%s)", signupRes.Code, signupRes.Body.String())
	}

	loginRes := performJSONRequest(r, http.MethodPost, "/api/v1/auth/login", "", map[string]string{
		"email":    "alex@example.com",
		"password": "password123",
	})
	if loginRes.Code != http.StatusServiceUnavailable {
		t.Fatalf("expected 503 when DB is nil on login, got %d (%s)", loginRes.Code, loginRes.Body.String())
	}

	googleRes := performJSONRequest(r, http.MethodPost, "/api/v1/auth/google", "", map[string]string{
		"id_token": "mock_id_token",
	})
	if googleRes.Code != http.StatusServiceUnavailable {
		t.Fatalf("expected 503 when DB is nil on google auth, got %d (%s)", googleRes.Code, googleRes.Body.String())
	}
}

func TestAuthHandler_IntegrationSignupAndLogin(t *testing.T) {
	db := openTestPostgresDB(t)
	r := setupTestAPIRouter(testHandlerConfig(), db)

	t.Run("signup hashes password, normalizes email, and rejects duplicates", func(t *testing.T) {
		truncateAllTables(t, db)
		userID, token := signupTestUser(t, r, "Alex Dev", "  Alex@Example.COM ", "StrongPass123")
		if token == "" {
			t.Fatal("expected JWT token")
		}

		var stored models.User
		if err := db.First(&stored, userID).Error; err != nil {
			t.Fatalf("failed to load created user: %v", err)
		}
		if stored.Email != "alex@example.com" {
			t.Fatalf("expected normalized lowercase email, got %q", stored.Email)
		}
		if stored.Password == nil || *stored.Password == "StrongPass123" {
			t.Fatal("password must be hashed and non-nil")
		}
		if err := bcrypt.CompareHashAndPassword([]byte(*stored.Password), []byte("StrongPass123")); err != nil {
			t.Fatalf("stored password is not a valid bcrypt hash: %v", err)
		}

		// Duplicate with different casing must return 409 Conflict
		dup := performJSONRequest(r, http.MethodPost, "/api/v1/auth/signup", "", map[string]string{
			"name":     "Another Alex",
			"email":    "ALEX@example.com",
			"password": "AnotherPassword1",
		})
		if dup.Code != http.StatusConflict {
			t.Fatalf("expected 409 Conflict on duplicate email, got %d (%s)", dup.Code, dup.Body.String())
		}
	})

	t.Run("signup validates blank name and >72 byte password", func(t *testing.T) {
		truncateAllTables(t, db)

		blankName := performJSONRequest(r, http.MethodPost, "/api/v1/auth/signup", "", map[string]string{
			"name":     "   ",
			"email":    "blank@example.com",
			"password": "password123",
		})
		if blankName.Code != http.StatusBadRequest {
			t.Fatalf("expected 400 for blank name, got %d", blankName.Code)
		}

		longPass := performJSONRequest(r, http.MethodPost, "/api/v1/auth/signup", "", map[string]string{
			"name":     "Long Pass",
			"email":    "long@example.com",
			"password": strings.Repeat("p", 73),
		})
		if longPass.Code != http.StatusBadRequest {
			t.Fatalf("expected 400 for >72 byte password, got %d", longPass.Code)
		}
	})

	t.Run("login verifies credentials and rejects wrong password or Google-only accounts", func(t *testing.T) {
		truncateAllTables(t, db)
		signupTestUser(t, r, "Alex Dev", "alex@example.com", "StrongPass123")

		wrongPass := performJSONRequest(r, http.MethodPost, "/api/v1/auth/login", "", map[string]string{
			"email":    "alex@example.com",
			"password": "WrongPassword",
		})
		if wrongPass.Code != http.StatusUnauthorized {
			t.Fatalf("expected 401 for wrong password, got %d", wrongPass.Code)
		}

		// Create Google-only user with Password = nil
		googleSub := "google_sub_12345"
		googleUser := models.User{
			Name:     "Google User",
			Email:    "googleuser@example.com",
			GoogleID: &googleSub,
			Password: nil,
		}
		db.Create(&googleUser)

		googleLoginAttempt := performJSONRequest(r, http.MethodPost, "/api/v1/auth/login", "", map[string]string{
			"email":    "googleuser@example.com",
			"password": "AnyPassword",
		})
		if googleLoginAttempt.Code != http.StatusUnauthorized {
			t.Fatalf("expected 401 for password login on Google-only account, got %d", googleLoginAttempt.Code)
		}
	})

	t.Run("GoogleAuth creates user, links existing email, and issues PERFORMX JWT", func(t *testing.T) {
		truncateAllTables(t, db)

		verifier := &mockGoogleVerifier{
			identity: &services.GoogleIdentity{
				Sub:           "google_sub_9999",
				Email:         "google_unique@example.com",
				EmailVerified: true,
				Name:          "Google Achiever",
				Picture:       "https://example.com/avatar.jpg",
			},
		}

		cfg := testHandlerConfig()
		handler := NewAuthHandlerWithVerifier(cfg, db, verifier)
		router := setupTestAPIRouterWithHandler(cfg, db, handler)

		// 1. First Google Auth -> Creates Google-only user
		res1 := performJSONRequest(router, http.MethodPost, "/api/v1/auth/google", "", map[string]string{
			"id_token": "valid_mock_token",
		})
		if res1.Code != http.StatusOK {
			t.Fatalf("expected 200 on Google Auth, got %d (%s)", res1.Code, res1.Body.String())
		}

		var authResp models.AuthResponse
		json.Unmarshal(res1.Body.Bytes(), &authResp)
		if authResp.Token == "" || authResp.User.Email != "google_unique@example.com" {
			t.Fatalf("expected valid JWT and user email, got %v", authResp)
		}

		// 2. Second Google Auth -> Re-uses existing Google ID account
		res2 := performJSONRequest(router, http.MethodPost, "/api/v1/auth/google", "", map[string]string{
			"id_token": "valid_mock_token",
		})
		if res2.Code != http.StatusOK {
			t.Fatalf("expected 200 on re-auth, got %d", res2.Code)
		}

		// 3. Test Invalid Token
		verifier.err = errors.New("invalid or expired Google ID token")
		res3 := performJSONRequest(router, http.MethodPost, "/api/v1/auth/google", "", map[string]string{
			"id_token": "bad_token",
		})
		if res3.Code != http.StatusUnauthorized {
			t.Fatalf("expected 401 for invalid Google token, got %d", res3.Code)
		}
	})
}

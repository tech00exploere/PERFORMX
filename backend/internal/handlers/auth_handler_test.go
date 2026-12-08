package handlers

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"performax/backend/internal/models"
	mongorepo "performax/backend/internal/repositories/mongodb"
	"performax/backend/internal/services"

	"github.com/gin-gonic/gin"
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

func TestAuthHandler_NilRepoFailsClosed(t *testing.T) {
	r := setupTestAPIRouter(testHandlerConfig())

	signupRes := performJSONRequest(r, http.MethodPost, "/api/v1/auth/signup", "", map[string]string{
		"name":     "Alex",
		"email":    "alex@example.com",
		"password": "password123",
	})
	if signupRes.Code != http.StatusServiceUnavailable {
		t.Fatalf("expected 503 when repo is nil on signup, got %d (%s)", signupRes.Code, signupRes.Body.String())
	}

	loginRes := performJSONRequest(r, http.MethodPost, "/api/v1/auth/login", "", map[string]string{
		"email":    "alex@example.com",
		"password": "password123",
	})
	if loginRes.Code != http.StatusServiceUnavailable {
		t.Fatalf("expected 503 when repo is nil on login, got %d (%s)", loginRes.Code, loginRes.Body.String())
	}

	googleRes := performJSONRequest(r, http.MethodPost, "/api/v1/auth/google", "", map[string]string{
		"id_token": "mock_id_token",
	})
	if googleRes.Code != http.StatusServiceUnavailable {
		t.Fatalf("expected 503 when repo is nil on google auth, got %d (%s)", googleRes.Code, googleRes.Body.String())
	}
}

func TestAuthHandler_ValidationRules(t *testing.T) {
	gin.SetMode(gin.TestMode)
	r := gin.New()
	handler := NewAuthHandler(testHandlerConfig(), nil)

	r.POST("/api/v1/auth/signup", handler.Signup)
	r.POST("/api/v1/auth/google", handler.GoogleAuth)

	w1 := httptest.NewRecorder()
	payload1 := `{"name": " ", "email": "alex@example.com", "password": "password123"}`
	req1, _ := http.NewRequest("POST", "/api/v1/auth/signup", strings.NewReader(payload1))
	req1.Header.Set("Content-Type", "application/json")
	r.ServeHTTP(w1, req1)

	if w1.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for blank name on signup, got %d", w1.Code)
	}

	w2 := httptest.NewRecorder()
	payload2 := `{"id_token": " ", "access_token": " "}`
	req2, _ := http.NewRequest("POST", "/api/v1/auth/google", strings.NewReader(payload2))
	req2.Header.Set("Content-Type", "application/json")
	r.ServeHTTP(w2, req2)

	if w2.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for empty tokens on google auth, got %d", w2.Code)
	}
}

func TestAuthHandler_IntegrationSignupLoginAndGoogle(t *testing.T) {
	db := openTestMongoDB(t)
	cfg := testHandlerConfig()
	r := setupTestAPIRouterWithDB(cfg, db)
	userRepo := mongorepo.NewUserRepository(db)

	t.Run("signup hashes password, normalizes email, and rejects duplicates", func(t *testing.T) {
		truncateMongoCollections(t, db)
		userID, token := signupTestUser(t, r, "Alex Dev", "  Alex@Example.COM ", "StrongPass123")
		if token == "" {
			t.Fatal("expected JWT token")
		}

		stored, err := userRepo.FindByID(context.Background(), userID)
		if err != nil {
			t.Fatalf("failed to load created user from MongoDB: %v", err)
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

		// Duplicate with different casing must fail via MongoDB unique index -> 409 Conflict
		dup := performJSONRequest(r, http.MethodPost, "/api/v1/auth/signup", "", map[string]string{
			"name":     "Another Alex",
			"email":    "ALEX@example.com",
			"password": "AnotherPassword1",
		})
		if dup.Code != http.StatusConflict {
			t.Fatalf("expected 409 Conflict on duplicate email, got %d (%s)", dup.Code, dup.Body.String())
		}

		// >72 byte password -> 400
		longPass := performJSONRequest(r, http.MethodPost, "/api/v1/auth/signup", "", map[string]string{
			"name":     "Long Pass",
			"email":    "long@example.com",
			"password": strings.Repeat("p", 73),
		})
		if longPass.Code != http.StatusBadRequest {
			t.Fatalf("expected 400 for >72 byte password, got %d", longPass.Code)
		}
	})

	t.Run("login verifies credentials, normalizes email, and rejects Google-only password login", func(t *testing.T) {
		truncateMongoCollections(t, db)
		signupTestUser(t, r, "Alex Dev", "alex@example.com", "StrongPass123")

		validLogin := performJSONRequest(r, http.MethodPost, "/api/v1/auth/login", "", map[string]string{
			"email":    "  ALEX@Example.COM ",
			"password": "StrongPass123",
		})
		if validLogin.Code != http.StatusOK {
			t.Fatalf("expected 200 for normalized email login, got %d (%s)", validLogin.Code, validLogin.Body.String())
		}

		wrongPass := performJSONRequest(r, http.MethodPost, "/api/v1/auth/login", "", map[string]string{
			"email":    "alex@example.com",
			"password": "WrongPassword",
		})
		if wrongPass.Code != http.StatusUnauthorized {
			t.Fatalf("expected 401 for wrong password, got %d", wrongPass.Code)
		}

		invalidEmail := performJSONRequest(r, http.MethodPost, "/api/v1/auth/login", "", map[string]string{
			"email":    "not-an-email",
			"password": "StrongPass123",
		})
		if invalidEmail.Code != http.StatusBadRequest {
			t.Fatalf("expected 400 for invalid email format, got %d", invalidEmail.Code)
		}

		googleSub := "google_sub_12345"
		if err := userRepo.CreateUser(context.Background(), &models.User{
			Name:     "Google User",
			Email:    "googleuser@example.com",
			GoogleID: &googleSub,
			Password: nil,
		}); err != nil {
			t.Fatalf("failed to seed Google-only user: %v", err)
		}

		googleLoginAttempt := performJSONRequest(r, http.MethodPost, "/api/v1/auth/login", "", map[string]string{
			"email":    "googleuser@example.com",
			"password": "AnyPassword",
		})
		if googleLoginAttempt.Code != http.StatusUnauthorized {
			t.Fatalf("expected 401 for password login on Google-only account, got %d", googleLoginAttempt.Code)
		}
	})

	t.Run("GoogleAuth creates user, links existing email, validates payload, and issues JWT", func(t *testing.T) {
		truncateMongoCollections(t, db)

		verifier := &mockGoogleVerifier{
			identity: &services.GoogleIdentity{
				Sub:           "google_sub_9999",
				Email:         "google_unique@example.com",
				EmailVerified: true,
				Name:          "Google Achiever",
				Picture:       "https://example.com/avatar.jpg",
			},
		}

		handler := NewAuthHandlerWithVerifier(cfg, userRepo, verifier)
		router := setupTestAPIRouterWithAuthHandler(cfg, db, handler)

		emptyRes := performJSONRequest(router, http.MethodPost, "/api/v1/auth/google", "", map[string]string{
			"id_token":     "   ",
			"access_token": "",
		})
		if emptyRes.Code != http.StatusBadRequest {
			t.Fatalf("expected 400 when both tokens are empty, got %d (%s)", emptyRes.Code, emptyRes.Body.String())
		}

		res1 := performJSONRequest(router, http.MethodPost, "/api/v1/auth/google", "", map[string]string{
			"id_token": "valid_mock_token",
		})
		if res1.Code != http.StatusOK {
			t.Fatalf("expected 200 on Google Auth, got %d (%s)", res1.Code, res1.Body.String())
		}

		var authResp models.AuthResponse
		if err := json.Unmarshal(res1.Body.Bytes(), &authResp); err != nil {
			t.Fatalf("failed to decode auth response: %v", err)
		}
		if authResp.Token == "" || authResp.User.Email != "google_unique@example.com" {
			t.Fatalf("expected valid JWT and user email, got %+v", authResp)
		}

		res2 := performJSONRequest(router, http.MethodPost, "/api/v1/auth/google", "", map[string]string{
			"id_token": "valid_mock_token",
		})
		if res2.Code != http.StatusOK {
			t.Fatalf("expected 200 on re-auth, got %d", res2.Code)
		}

		// Link existing email+password account
		existingID, _ := signupTestUser(t, router, "Email First", "linkme@example.com", "StrongPass123")
		verifier.identity = &services.GoogleIdentity{
			Sub:           "google_sub_linked",
			Email:         "LinkMe@Example.com",
			EmailVerified: true,
			Name:          "Email First",
			Picture:       "https://example.com/linked.jpg",
		}
		linkRes := performJSONRequest(router, http.MethodPost, "/api/v1/auth/google", "", map[string]string{
			"access_token": "valid_access_token",
		})
		if linkRes.Code != http.StatusOK {
			t.Fatalf("expected 200 linking existing email account, got %d (%s)", linkRes.Code, linkRes.Body.String())
		}
		var linkedResp models.AuthResponse
		if err := json.Unmarshal(linkRes.Body.Bytes(), &linkedResp); err != nil {
			t.Fatalf("failed to decode linked response: %v", err)
		}
		if linkedResp.User.ID != existingID {
			t.Fatalf("expected linked user ID %s, got %s", existingID.Hex(), linkedResp.User.ID.Hex())
		}

		postLinkEmailLogin := performJSONRequest(router, http.MethodPost, "/api/v1/auth/login", "", map[string]string{
			"email":    "linkme@example.com",
			"password": "StrongPass123",
		})
		if postLinkEmailLogin.Code != http.StatusOK {
			t.Fatalf("expected password login to remain active after Google link, got %d", postLinkEmailLogin.Code)
		}

		verifier.err = errors.New("invalid or expired Google ID token")
		res3 := performJSONRequest(router, http.MethodPost, "/api/v1/auth/google", "", map[string]string{
			"id_token": "bad_token",
		})
		if res3.Code != http.StatusUnauthorized {
			t.Fatalf("expected 401 for invalid Google token, got %d", res3.Code)
		}
	})
}

package handlers

import (
	"encoding/json"
	"net/http"
	"strings"
	"testing"

	"performax/backend/internal/models"

	"golang.org/x/crypto/bcrypt"
)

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
		if stored.Password == "StrongPass123" {
			t.Fatal("password must not be stored in plaintext")
		}
		if err := bcrypt.CompareHashAndPassword([]byte(stored.Password), []byte("StrongPass123")); err != nil {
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

	t.Run("login verifies credentials and rejects wrong password or unknown user", func(t *testing.T) {
		truncateAllTables(t, db)
		signupTestUser(t, r, "Alex Dev", "alex@example.com", "StrongPass123")

		wrongPass := performJSONRequest(r, http.MethodPost, "/api/v1/auth/login", "", map[string]string{
			"email":    "alex@example.com",
			"password": "WrongPassword",
		})
		if wrongPass.Code != http.StatusUnauthorized {
			t.Fatalf("expected 401 for wrong password, got %d", wrongPass.Code)
		}

		unknownUser := performJSONRequest(r, http.MethodPost, "/api/v1/auth/login", "", map[string]string{
			"email":    "nobody@example.com",
			"password": "StrongPass123",
		})
		if unknownUser.Code != http.StatusUnauthorized {
			t.Fatalf("expected 401 for unknown user, got %d", unknownUser.Code)
		}

		okLogin := performJSONRequest(r, http.MethodPost, "/api/v1/auth/login", "", map[string]string{
			"email":    "ALEX@Example.com",
			"password": "StrongPass123",
		})
		if okLogin.Code != http.StatusOK {
			t.Fatalf("expected 200 on valid login, got %d (%s)", okLogin.Code, okLogin.Body.String())
		}

		var authResp models.AuthResponse
		if err := json.Unmarshal(okLogin.Body.Bytes(), &authResp); err != nil {
			t.Fatalf("failed to parse login response: %v", err)
		}
		if authResp.Token == "" {
			t.Fatal("expected JWT token on login")
		}
	})
}

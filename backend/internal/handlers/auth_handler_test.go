package handlers

import (
	"context"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"performax/backend/internal/services"

	"github.com/gin-gonic/gin"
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

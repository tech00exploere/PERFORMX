package router

import (
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"performax/backend/internal/config"

	"github.com/gin-gonic/gin"
)

func testRouterConfig() *config.Config {
	return &config.Config{
		JWTSecret:          strings.Repeat("k", config.MinJWTSecretLength),
		CORSAllowedOrigins: []string{"http://localhost:3000", "https://performx.app"},
	}
}

func TestCORS_AllowlistAndNoOrigin(t *testing.T) {
	gin.SetMode(gin.TestMode)
	r := SetupRouter(testRouterConfig(), nil)

	t.Run("allows request without Origin header", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/health", nil)
		w := httptest.NewRecorder()
		r.ServeHTTP(w, req)

		if w.Code != http.StatusOK {
			t.Fatalf("expected 200, got %d", w.Code)
		}
		if got := w.Header().Get("Access-Control-Allow-Origin"); got != "" {
			t.Fatalf("expected no Access-Control-Allow-Origin without Origin, got %q", got)
		}
	})

	t.Run("echoes allowlisted Origin and credentials", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodOptions, "/api/v1/auth/login", nil)
		req.Header.Set("Origin", "http://localhost:3000")
		w := httptest.NewRecorder()
		r.ServeHTTP(w, req)

		if w.Code != http.StatusNoContent {
			t.Fatalf("expected 204, got %d", w.Code)
		}
		if got := w.Header().Get("Access-Control-Allow-Origin"); got != "http://localhost:3000" {
			t.Fatalf("expected echoed origin, got %q", got)
		}
		if got := w.Header().Get("Access-Control-Allow-Credentials"); got != "true" {
			t.Fatalf("expected Allow-Credentials=true, got %q", got)
		}
		if got := w.Header().Get("Vary"); !strings.Contains(got, "Origin") {
			t.Fatalf("expected Vary: Origin, got %q", got)
		}
	})

	t.Run("omits CORS headers for disallowed Origin on GET", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/health", nil)
		req.Header.Set("Origin", "https://evil.example")
		w := httptest.NewRecorder()
		r.ServeHTTP(w, req)

		if w.Code != http.StatusOK {
			t.Fatalf("expected 200, got %d", w.Code)
		}
		if got := w.Header().Get("Access-Control-Allow-Origin"); got != "" {
			t.Fatalf("expected empty Access-Control-Allow-Origin, got %q", got)
		}
		if got := w.Header().Get("Access-Control-Allow-Credentials"); got != "" {
			t.Fatalf("expected empty Access-Control-Allow-Credentials, got %q", got)
		}
	})

	t.Run("rejects preflight OPTIONS from disallowed Origin", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodOptions, "/api/v1/auth/login", nil)
		req.Header.Set("Origin", "https://evil.example")
		w := httptest.NewRecorder()
		r.ServeHTTP(w, req)

		if w.Code != http.StatusForbidden {
			t.Fatalf("expected 403, got %d", w.Code)
		}
		if got := w.Header().Get("Access-Control-Allow-Origin"); got != "" {
			t.Fatalf("expected empty Access-Control-Allow-Origin, got %q", got)
		}
	})
}

func TestRouter_ProtectedEndpointsRequireJWT(t *testing.T) {
	gin.SetMode(gin.TestMode)
	r := SetupRouter(testRouterConfig(), nil)

	for _, path := range []string{"/api/v1/goals", "/api/v1/track/trackers", "/api/v1/analytics/summary"} {
		req := httptest.NewRequest(http.MethodGet, path, nil)
		w := httptest.NewRecorder()
		r.ServeHTTP(w, req)

		if w.Code != http.StatusUnauthorized {
			t.Fatalf("expected 401 for unauthenticated GET %s, got %d", path, w.Code)
		}
	}
}

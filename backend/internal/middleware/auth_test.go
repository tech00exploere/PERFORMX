package middleware

import (
	"encoding/base64"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"performax/backend/internal/config"

	"github.com/gin-gonic/gin"
	"github.com/golang-jwt/jwt/v5"
	"go.mongodb.org/mongo-driver/v2/bson"
)

func setupMiddlewareTestRouter(cfg *config.Config) *gin.Engine {
	gin.SetMode(gin.TestMode)
	r := gin.New()
	r.Use(AuthMiddleware(cfg))
	r.GET("/protected", func(c *gin.Context) {
		userID, ok := UserIDFromContext(c)
		if !ok {
			return
		}
		c.JSON(http.StatusOK, gin.H{"user_id": userID.Hex()})
	})
	return r
}

func testAuthConfig() *config.Config {
	return &config.Config{
		JWTSecret: strings.Repeat("s", config.MinJWTSecretLength),
	}
}

func signTestToken(t *testing.T, method jwt.SigningMethod, secret string, claims jwt.Claims) string {
	t.Helper()
	token := jwt.NewWithClaims(method, claims)
	signed, err := token.SignedString([]byte(secret))
	if err != nil {
		t.Fatalf("failed to sign test token: %v", err)
	}
	return signed
}

func TestAuthMiddleware_ValidHS256Token(t *testing.T) {
	cfg := testAuthConfig()
	router := setupMiddlewareTestRouter(cfg)
	userHex := bson.NewObjectID().Hex()

	token := signTestToken(t, jwt.SigningMethodHS256, cfg.JWTSecret, AuthClaims{
		UserID: userHex,
		RegisteredClaims: jwt.RegisteredClaims{
			ExpiresAt: jwt.NewNumericDate(time.Now().Add(time.Hour)),
		},
	})

	req := httptest.NewRequest(http.MethodGet, "/protected", nil)
	req.Header.Set("Authorization", "Bearer "+token)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d (%s)", w.Code, w.Body.String())
	}
	if !strings.Contains(w.Body.String(), userHex) {
		t.Fatalf("expected user hex %s in body, got %s", userHex, w.Body.String())
	}
}

func TestAuthMiddleware_RejectsInvalidTokens(t *testing.T) {
	cfg := testAuthConfig()
	router := setupMiddlewareTestRouter(cfg)
	validUserHex := bson.NewObjectID().Hex()

	unsignedNone := base64.RawURLEncoding.EncodeToString([]byte(`{"alg":"none","typ":"JWT"}`)) +
		"." +
		base64.RawURLEncoding.EncodeToString([]byte(`{"user_id":"`+validUserHex+`","exp":4102444800}`)) +
		"."

	cases := []struct {
		name   string
		header string
	}{
		{name: "missing header", header: ""},
		{name: "wrong scheme", header: "Basic abc"},
		{name: "empty bearer", header: "Bearer "},
		{name: "extra whitespace", header: "Bearer  token"},
		{
			name: "expired token",
			header: "Bearer " + signTestToken(t, jwt.SigningMethodHS256, cfg.JWTSecret, AuthClaims{
				UserID: validUserHex,
				RegisteredClaims: jwt.RegisteredClaims{
					ExpiresAt: jwt.NewNumericDate(time.Now().Add(-time.Minute)),
				},
			}),
		},
		{
			name: "missing exp claim",
			header: "Bearer " + signTestToken(t, jwt.SigningMethodHS256, cfg.JWTSecret, AuthClaims{
				UserID: validUserHex,
			}),
		},
		{
			name: "wrong secret",
			header: "Bearer " + signTestToken(t, jwt.SigningMethodHS256, strings.Repeat("z", 32), AuthClaims{
				UserID: validUserHex,
				RegisteredClaims: jwt.RegisteredClaims{
					ExpiresAt: jwt.NewNumericDate(time.Now().Add(time.Hour)),
				},
			}),
		},
		{
			name: "disallowed HS512 algorithm",
			header: "Bearer " + signTestToken(t, jwt.SigningMethodHS512, cfg.JWTSecret, AuthClaims{
				UserID: validUserHex,
				RegisteredClaims: jwt.RegisteredClaims{
					ExpiresAt: jwt.NewNumericDate(time.Now().Add(time.Hour)),
				},
			}),
		},
		{
			name: "empty user_id",
			header: "Bearer " + signTestToken(t, jwt.SigningMethodHS256, cfg.JWTSecret, AuthClaims{
				UserID: "",
				RegisteredClaims: jwt.RegisteredClaims{
					ExpiresAt: jwt.NewNumericDate(time.Now().Add(time.Hour)),
				},
			}),
		},
		{
			name: "invalid hex user_id",
			header: "Bearer " + signTestToken(t, jwt.SigningMethodHS256, cfg.JWTSecret, AuthClaims{
				UserID: "not-a-valid-objectid",
				RegisteredClaims: jwt.RegisteredClaims{
					ExpiresAt: jwt.NewNumericDate(time.Now().Add(time.Hour)),
				},
			}),
		},
		{
			name:   "alg none",
			header: "Bearer " + unsignedNone,
		},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			req := httptest.NewRequest(http.MethodGet, "/protected", nil)
			if tc.header != "" {
				req.Header.Set("Authorization", tc.header)
			}
			w := httptest.NewRecorder()
			router.ServeHTTP(w, req)

			if w.Code != http.StatusUnauthorized {
				t.Fatalf("expected 401 for %s, got %d (%s)", tc.name, w.Code, w.Body.String())
			}
		})
	}
}

func TestAuthMiddleware_MissingSecretFailsClosed(t *testing.T) {
	router := setupMiddlewareTestRouter(&config.Config{JWTSecret: ""})
	req := httptest.NewRequest(http.MethodGet, "/protected", nil)
	req.Header.Set("Authorization", "Bearer anything")
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusInternalServerError {
		t.Fatalf("expected 500 when JWT secret is missing, got %d", w.Code)
	}
}

func TestUserIDFromContext_InvalidValuesAbortWith401(t *testing.T) {
	gin.SetMode(gin.TestMode)

	for _, name := range []string{"missing", "wrong_type", "zero_oid"} {
		t.Run(name, func(t *testing.T) {
			r := gin.New()
			r.GET("/test", func(c *gin.Context) {
				switch name {
				case "wrong_type":
					c.Set(ContextUserIDKey, "123")
				case "zero_oid":
					c.Set(ContextUserIDKey, bson.ZeroObjectID)
				}
				if _, ok := UserIDFromContext(c); !ok {
					return
				}
				c.Status(http.StatusOK)
			})

			req := httptest.NewRequest(http.MethodGet, "/test", nil)
			w := httptest.NewRecorder()
			r.ServeHTTP(w, req)

			if w.Code != http.StatusUnauthorized {
				t.Fatalf("expected 401, got %d", w.Code)
			}
		})
	}
}

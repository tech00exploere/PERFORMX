package services

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

func TestDefaultGoogleTokenVerifier_IDTokenAndAudience(t *testing.T) {
	const allowedClient = "758111098264-web.apps.googleusercontent.com"
	futureExp := fmt.Sprintf("%d", time.Now().Add(time.Hour).Unix())

	tokenInfoSrv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		idTok := r.URL.Query().Get("id_token")
		switch idTok {
		case "valid-id-token":
			_ = json.NewEncoder(w).Encode(map[string]interface{}{
				"sub":            "sub_123",
				"email":          "  Alex.Dev@Example.COM ",
				"email_verified": "true",
				"name":           "Alex Dev",
				"picture":        "https://example.com/pic.png",
				"aud":            allowedClient,
				"exp":            futureExp,
			})
		case "wrong-aud-token":
			_ = json.NewEncoder(w).Encode(map[string]interface{}{
				"sub":            "sub_123",
				"email":          "alex@example.com",
				"email_verified": true,
				"aud":            "other-client.apps.googleusercontent.com",
				"exp":            futureExp,
			})
		case "unverified-token":
			_ = json.NewEncoder(w).Encode(map[string]interface{}{
				"sub":            "sub_123",
				"email":          "alex@example.com",
				"email_verified": false,
				"aud":            allowedClient,
				"exp":            futureExp,
			})
		case "expired-token":
			_ = json.NewEncoder(w).Encode(map[string]interface{}{
				"sub":            "sub_123",
				"email":          "alex@example.com",
				"email_verified": true,
				"aud":            allowedClient,
				"exp":            fmt.Sprintf("%d", time.Now().Add(-time.Minute).Unix()),
			})
		default:
			w.WriteHeader(http.StatusBadRequest)
		}
	}))
	defer tokenInfoSrv.Close()

	userInfoSrv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		_ = json.NewEncoder(w).Encode(map[string]interface{}{
			"sub":            "fallback_sub",
			"email":          "fallback@example.com",
			"email_verified": true,
		})
	}))
	defer userInfoSrv.Close()

	verifier := NewGoogleTokenVerifierWithEndpoints(
		[]string{allowedClient},
		tokenInfoSrv.Client(),
		tokenInfoSrv.URL,
		userInfoSrv.URL,
	)

	t.Run("rejects empty tokens", func(t *testing.T) {
		if _, err := verifier.VerifyToken(context.Background(), " ", ""); err == nil {
			t.Fatal("expected error when both id_token and access_token are empty")
		}
	})

	t.Run("accepts valid id_token and normalizes claims", func(t *testing.T) {
		identity, err := verifier.VerifyToken(context.Background(), "valid-id-token", "")
		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if identity.Sub != "sub_123" || identity.Email != "alex.dev@example.com" || identity.Name != "Alex Dev" {
			t.Fatalf("unexpected identity: %+v", identity)
		}
	})

	t.Run("rejects wrong audience and never falls back to access_token", func(t *testing.T) {
		_, err := verifier.VerifyToken(context.Background(), "wrong-aud-token", "valid-access-token")
		if err == nil || !strings.Contains(err.Error(), "audience") {
			t.Fatalf("expected audience mismatch error, got %v", err)
		}
	})

	t.Run("rejects unverified email", func(t *testing.T) {
		_, err := verifier.VerifyToken(context.Background(), "unverified-token", "")
		if err == nil || !strings.Contains(err.Error(), "not verified") {
			t.Fatalf("expected unverified email error, got %v", err)
		}
	})

	t.Run("rejects expired id_token", func(t *testing.T) {
		_, err := verifier.VerifyToken(context.Background(), "expired-token", "")
		if err == nil || !strings.Contains(err.Error(), "expired") {
			t.Fatalf("expected expired token error, got %v", err)
		}
	})
}

func TestDefaultGoogleTokenVerifier_AccessTokenFlow(t *testing.T) {
	const allowedClient = "758111098264-web.apps.googleusercontent.com"

	tokenInfoSrv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		accessTok := r.URL.Query().Get("access_token")
		switch accessTok {
		case "web-access-token":
			_ = json.NewEncoder(w).Encode(map[string]interface{}{
				"aud":        allowedClient,
				"expires_in": "3599",
			})
		case "foreign-access-token":
			_ = json.NewEncoder(w).Encode(map[string]interface{}{
				"aud":        "foreign-app.apps.googleusercontent.com",
				"expires_in": "3599",
			})
		default:
			w.WriteHeader(http.StatusBadRequest)
		}
	}))
	defer tokenInfoSrv.Close()

	userInfoSrv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Header.Get("Authorization") != "Bearer web-access-token" {
			w.WriteHeader(http.StatusUnauthorized)
			return
		}
		_ = json.NewEncoder(w).Encode(map[string]interface{}{
			"sub":            "google_web_sub",
			"email":          "webuser@example.com",
			"email_verified": true,
			"name":           "Web User",
			"picture":        "https://example.com/web.png",
		})
	}))
	defer userInfoSrv.Close()

	verifier := NewGoogleTokenVerifierWithEndpoints(
		[]string{allowedClient},
		tokenInfoSrv.Client(),
		tokenInfoSrv.URL,
		userInfoSrv.URL,
	)

	t.Run("verifies access_token audience and fetches userinfo", func(t *testing.T) {
		identity, err := verifier.VerifyToken(context.Background(), "", "web-access-token")
		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if identity.Sub != "google_web_sub" || identity.Email != "webuser@example.com" {
			t.Fatalf("unexpected identity: %+v", identity)
		}
	})

	t.Run("rejects access_token minted for another OAuth client", func(t *testing.T) {
		_, err := verifier.VerifyToken(context.Background(), "", "foreign-access-token")
		if err == nil || !strings.Contains(err.Error(), "audience") {
			t.Fatalf("expected audience mismatch error, got %v", err)
		}
	})
}

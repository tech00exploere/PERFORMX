package config

import (
	"strings"
	"testing"
)

func TestLoadConfig_Validation(t *testing.T) {
	validSecret := strings.Repeat("a", MinJWTSecretLength)

	t.Run("missing JWT_SECRET fails", func(t *testing.T) {
		t.Setenv("JWT_SECRET", "")

		if _, err := LoadConfig(); err == nil {
			t.Fatal("expected error when JWT_SECRET is empty")
		}
	})

	t.Run("short JWT_SECRET fails", func(t *testing.T) {
		t.Setenv("JWT_SECRET", "too-short")

		if _, err := LoadConfig(); err == nil {
			t.Fatal("expected error when JWT_SECRET is shorter than minimum")
		}
	})

	t.Run("defaults MongoDB settings when unset", func(t *testing.T) {
		t.Setenv("JWT_SECRET", validSecret)
		t.Setenv("MONGODB_URI", "")
		t.Setenv("MONGODB_NAME", "")

		cfg, err := LoadConfig()
		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if cfg.MongoDBURI != "mongodb://localhost:27017" {
			t.Fatalf("expected default MongoDBURI, got %q", cfg.MongoDBURI)
		}
		if cfg.MongoDBName != "performax_db" {
			t.Fatalf("expected default MongoDBName 'performax_db', got %q", cfg.MongoDBName)
		}
	})

	t.Run("invalid MONGO_TIMEOUT_SECS fails", func(t *testing.T) {
		t.Setenv("JWT_SECRET", validSecret)
		t.Setenv("MONGO_TIMEOUT_SECS", "0")

		if _, err := LoadConfig(); err == nil {
			t.Fatal("expected error for non-positive MONGO_TIMEOUT_SECS")
		}
	})
}

func TestLoadConfig_DefaultsAndCORS(t *testing.T) {
	validSecret := strings.Repeat("x", MinJWTSecretLength)
	t.Setenv("JWT_SECRET", validSecret)
	t.Setenv("CORS_ALLOWED_ORIGINS", " http://localhost:3000 , , https://app.example.com ")

	cfg, err := LoadConfig()
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	if len(cfg.CORSAllowedOrigins) != 2 ||
		cfg.CORSAllowedOrigins[0] != "http://localhost:3000" ||
		cfg.CORSAllowedOrigins[1] != "https://app.example.com" {
		t.Fatalf("unexpected CORSAllowedOrigins: %#v", cfg.CORSAllowedOrigins)
	}

	t.Run("merges GOOGLE_ALLOWED_CLIENT_IDS and GOOGLE_WEB_CLIENT_ID without duplicates", func(t *testing.T) {
		t.Setenv("GOOGLE_WEB_CLIENT_ID", "web-client.apps.googleusercontent.com")
		t.Setenv("GOOGLE_ALLOWED_CLIENT_IDS", "android-client.apps.googleusercontent.com, web-client.apps.googleusercontent.com ")

		googleCfg, err := LoadConfig()
		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if googleCfg.GoogleWebClientID != "web-client.apps.googleusercontent.com" {
			t.Fatalf("unexpected GoogleWebClientID: %q", googleCfg.GoogleWebClientID)
		}
		if len(googleCfg.GoogleAllowedClientIDs) != 2 {
			t.Fatalf("expected 2 unique allowed client IDs, got %#v", googleCfg.GoogleAllowedClientIDs)
		}
	})
}

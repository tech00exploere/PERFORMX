package services

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/url"
	"strings"
	"time"
)

type GoogleIdentity struct {
	Sub           string `json:"sub"`
	Email         string `json:"email"`
	EmailVerified bool   `json:"email_verified"`
	Name          string `json:"name"`
	Picture       string `json:"picture"`
}

type GoogleTokenVerifier interface {
	VerifyIDToken(ctx context.Context, idToken string) (*GoogleIdentity, error)
}

type DefaultGoogleTokenVerifier struct {
	client          *http.Client
	expectedClientID string
}

func NewGoogleTokenVerifier(expectedClientID string) GoogleTokenVerifier {
	return &DefaultGoogleTokenVerifier{
		client:          &http.Client{Timeout: 10 * time.Second},
		expectedClientID: expectedClientID,
	}
}

func (v *DefaultGoogleTokenVerifier) VerifyIDToken(ctx context.Context, idToken string) (*GoogleIdentity, error) {
	token := strings.TrimSpace(idToken)
	if token == "" {
		return nil, errors.New("id_token cannot be blank")
	}

	endpoint := fmt.Sprintf("https://oauth2.googleapis.com/tokeninfo?id_token=%s", url.QueryEscape(token))
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, endpoint, nil)
	if err != nil {
		return nil, fmt.Errorf("failed to create google token verification request: %w", err)
	}

	resp, err := v.client.Do(req)
	if err != nil {
		return nil, fmt.Errorf("failed to verify google token with identity service: %w", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		return nil, errors.New("invalid or expired Google ID token")
	}

	var raw map[string]interface{}
	if err := json.NewDecoder(resp.Body).Decode(&raw); err != nil {
		return nil, errors.New("failed to parse Google token verification response")
	}

	// Verify audience if configured
	if v.expectedClientID != "" {
		aud, _ := raw["aud"].(string)
		if aud != v.expectedClientID {
			// Also check azp
			azp, _ := raw["azp"].(string)
			if azp != v.expectedClientID {
				return nil, errors.New("token audience mismatch")
			}
		}
	}

	// Verify email_verified
	emailVerified := false
	switch v := raw["email_verified"].(type) {
	case bool:
		emailVerified = v
	case string:
		emailVerified = v == "true"
	}

	if !emailVerified {
		return nil, errors.New("google account email is not verified")
	}

	sub, _ := raw["sub"].(string)
	if strings.TrimSpace(sub) == "" {
		return nil, errors.New("missing sub claim in Google token")
	}

	email, _ := raw["email"].(string)
	if strings.TrimSpace(email) == "" {
		return nil, errors.New("missing email claim in Google token")
	}

	name, _ := raw["name"].(string)
	picture, _ := raw["picture"].(string)

	return &GoogleIdentity{
		Sub:           sub,
		Email:         strings.ToLower(strings.TrimSpace(email)),
		EmailVerified: emailVerified,
		Name:          name,
		Picture:       picture,
	}, nil
}

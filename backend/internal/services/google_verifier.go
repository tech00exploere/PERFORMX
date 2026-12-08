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
	VerifyToken(ctx context.Context, idToken, accessToken string) (*GoogleIdentity, error)
}

type DefaultGoogleTokenVerifier struct {
	client           *http.Client
	expectedClientID string
}

func NewGoogleTokenVerifier(expectedClientID string) GoogleTokenVerifier {
	return &DefaultGoogleTokenVerifier{
		client:           &http.Client{Timeout: 10 * time.Second},
		expectedClientID: expectedClientID,
	}
}

func (v *DefaultGoogleTokenVerifier) VerifyToken(ctx context.Context, idToken, accessToken string) (*GoogleIdentity, error) {
	idTok := strings.TrimSpace(idToken)
	accessTok := strings.TrimSpace(accessToken)

	if idTok == "" && accessTok == "" {
		return nil, errors.New("either id_token or access_token must be provided")
	}

	if idTok != "" {
		identity, err := v.verifyIDToken(ctx, idTok)
		if err == nil {
			return identity, nil
		}
		if accessTok == "" {
			return nil, err
		}
	}

	return v.verifyAccessToken(ctx, accessTok)
}

func (v *DefaultGoogleTokenVerifier) verifyIDToken(ctx context.Context, idToken string) (*GoogleIdentity, error) {
	endpoint := fmt.Sprintf("https://oauth2.googleapis.com/tokeninfo?id_token=%s", url.QueryEscape(idToken))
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

	if v.expectedClientID != "" {
		aud, _ := raw["aud"].(string)
		azp, _ := raw["azp"].(string)
		if aud != v.expectedClientID && azp != v.expectedClientID {
			return nil, errors.New("token audience mismatch")
		}
	}

	emailVerified := false
	switch val := raw["email_verified"].(type) {
	case bool:
		emailVerified = val
	case string:
		emailVerified = val == "true"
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

func (v *DefaultGoogleTokenVerifier) verifyAccessToken(ctx context.Context, accessToken string) (*GoogleIdentity, error) {
	endpoint := "https://www.googleapis.com/oauth2/v3/userinfo"
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, endpoint, nil)
	if err != nil {
		return nil, fmt.Errorf("failed to create userinfo request: %w", err)
	}
	req.Header.Set("Authorization", "Bearer "+accessToken)

	resp, err := v.client.Do(req)
	if err != nil {
		return nil, fmt.Errorf("failed to query google userinfo API: %w", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		return nil, errors.New("invalid or expired Google access token")
	}

	var raw map[string]interface{}
	if err := json.NewDecoder(resp.Body).Decode(&raw); err != nil {
		return nil, errors.New("failed to parse Google userinfo response")
	}

	emailVerified := false
	switch val := raw["email_verified"].(type) {
	case bool:
		emailVerified = val
	case string:
		emailVerified = val == "true"
	}

	if !emailVerified {
		return nil, errors.New("google account email is not verified")
	}

	sub, _ := raw["sub"].(string)
	if strings.TrimSpace(sub) == "" {
		return nil, errors.New("missing sub claim in Google userinfo")
	}

	email, _ := raw["email"].(string)
	if strings.TrimSpace(email) == "" {
		return nil, errors.New("missing email claim in Google userinfo")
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

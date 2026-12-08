package services

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/url"
	"strconv"
	"strings"
	"time"
)

const (
	defaultGoogleTokenInfoURL = "https://oauth2.googleapis.com/tokeninfo"
	defaultGoogleUserInfoURL  = "https://www.googleapis.com/oauth2/v3/userinfo"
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
	allowedClientIDs map[string]struct{}
	tokenInfoBaseURL string
	userInfoURL      string
}

func NewGoogleTokenVerifier(expectedClientID string) GoogleTokenVerifier {
	return NewGoogleTokenVerifierForClients([]string{expectedClientID})
}

func NewGoogleTokenVerifierForClients(allowedClientIDs []string) GoogleTokenVerifier {
	return NewGoogleTokenVerifierWithEndpoints(
		allowedClientIDs,
		&http.Client{Timeout: 10 * time.Second},
		defaultGoogleTokenInfoURL,
		defaultGoogleUserInfoURL,
	)
}

func NewGoogleTokenVerifierWithEndpoints(
	allowedClientIDs []string,
	client *http.Client,
	tokenInfoBaseURL string,
	userInfoURL string,
) GoogleTokenVerifier {
	allowed := make(map[string]struct{}, len(allowedClientIDs))
	for _, id := range allowedClientIDs {
		trimmed := strings.TrimSpace(id)
		if trimmed != "" {
			allowed[trimmed] = struct{}{}
		}
	}

	if client == nil {
		client = &http.Client{Timeout: 10 * time.Second}
	}
	if strings.TrimSpace(tokenInfoBaseURL) == "" {
		tokenInfoBaseURL = defaultGoogleTokenInfoURL
	}
	if strings.TrimSpace(userInfoURL) == "" {
		userInfoURL = defaultGoogleUserInfoURL
	}

	return &DefaultGoogleTokenVerifier{
		client:           client,
		allowedClientIDs: allowed,
		tokenInfoBaseURL: strings.TrimRight(tokenInfoBaseURL, "?"),
		userInfoURL:      userInfoURL,
	}
}

func (v *DefaultGoogleTokenVerifier) VerifyToken(ctx context.Context, idToken, accessToken string) (*GoogleIdentity, error) {
	idTok := strings.TrimSpace(idToken)
	accessTok := strings.TrimSpace(accessToken)

	if idTok == "" && accessTok == "" {
		return nil, errors.New("either id_token or access_token must be provided")
	}

	// Never fall back to access_token when an explicit id_token fails validation.
	if idTok != "" {
		return v.verifyIDToken(ctx, idTok)
	}

	return v.verifyAccessToken(ctx, accessTok)
}

func (v *DefaultGoogleTokenVerifier) verifyIDToken(ctx context.Context, idToken string) (*GoogleIdentity, error) {
	endpoint := fmt.Sprintf("%s?id_token=%s", v.tokenInfoBaseURL, url.QueryEscape(idToken))
	raw, err := v.fetchJSON(ctx, endpoint, "", "invalid or expired Google ID token")
	if err != nil {
		return nil, err
	}

	if err := v.validateNotExpired(raw); err != nil {
		return nil, err
	}
	if err := v.validateAudience(raw); err != nil {
		return nil, err
	}

	return parseGoogleIdentity(raw, "Google token")
}

func (v *DefaultGoogleTokenVerifier) verifyAccessToken(ctx context.Context, accessToken string) (*GoogleIdentity, error) {
	// When client ID allowlists are configured, bind the access token to an expected OAuth client via tokeninfo.
	if len(v.allowedClientIDs) > 0 {
		tokenInfoEndpoint := fmt.Sprintf("%s?access_token=%s", v.tokenInfoBaseURL, url.QueryEscape(accessToken))
		tokenInfoRaw, err := v.fetchJSON(ctx, tokenInfoEndpoint, "", "invalid or expired Google access token")
		if err != nil {
			return nil, err
		}
		if err := v.validateNotExpired(tokenInfoRaw); err != nil {
			return nil, err
		}
		if err := v.validateAudience(tokenInfoRaw); err != nil {
			return nil, err
		}
	}

	userInfoRaw, err := v.fetchJSON(ctx, v.userInfoURL, accessToken, "invalid or expired Google access token")
	if err != nil {
		return nil, err
	}

	return parseGoogleIdentity(userInfoRaw, "Google userinfo")
}

func (v *DefaultGoogleTokenVerifier) fetchJSON(
	ctx context.Context,
	endpoint string,
	bearerToken string,
	invalidStatusMsg string,
) (map[string]interface{}, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, endpoint, nil)
	if err != nil {
		return nil, fmt.Errorf("failed to create google verification request: %w", err)
	}
	if bearerToken != "" {
		req.Header.Set("Authorization", "Bearer "+bearerToken)
	}

	resp, err := v.client.Do(req)
	if err != nil {
		return nil, fmt.Errorf("failed to query Google identity service: %w", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		return nil, errors.New(invalidStatusMsg)
	}

	var raw map[string]interface{}
	if err := json.NewDecoder(resp.Body).Decode(&raw); err != nil {
		return nil, errors.New("failed to parse Google verification response")
	}
	return raw, nil
}

func (v *DefaultGoogleTokenVerifier) validateAudience(raw map[string]interface{}) error {
	if len(v.allowedClientIDs) == 0 {
		return nil
	}

	aud, _ := raw["aud"].(string)
	azp, _ := raw["azp"].(string)
	if _, ok := v.allowedClientIDs[strings.TrimSpace(aud)]; ok {
		return nil
	}
	if _, ok := v.allowedClientIDs[strings.TrimSpace(azp)]; ok {
		return nil
	}
	return errors.New("token audience mismatch")
}

func (v *DefaultGoogleTokenVerifier) validateNotExpired(raw map[string]interface{}) error {
	if expVal, ok := raw["exp"]; ok {
		expUnix, parsed := parseIntClaim(expVal)
		if !parsed || expUnix <= time.Now().Unix() {
			return errors.New("google token has expired")
		}
	}
	if expiresInVal, ok := raw["expires_in"]; ok {
		expiresIn, parsed := parseIntClaim(expiresInVal)
		if !parsed || expiresIn <= 0 {
			return errors.New("google token has expired")
		}
	}
	return nil
}

func parseIntClaim(val interface{}) (int64, bool) {
	switch typed := val.(type) {
	case float64:
		return int64(typed), true
	case int64:
		return typed, true
	case string:
		parsed, err := strconv.ParseInt(strings.TrimSpace(typed), 10, 64)
		if err != nil {
			return 0, false
		}
		return parsed, true
	default:
		return 0, false
	}
}

func parseGoogleIdentity(raw map[string]interface{}, source string) (*GoogleIdentity, error) {
	emailVerified := false
	switch val := raw["email_verified"].(type) {
	case bool:
		emailVerified = val
	case string:
		emailVerified = strings.EqualFold(strings.TrimSpace(val), "true")
	}

	if !emailVerified {
		return nil, errors.New("google account email is not verified")
	}

	sub, _ := raw["sub"].(string)
	sub = strings.TrimSpace(sub)
	if sub == "" {
		return nil, fmt.Errorf("missing sub claim in %s", source)
	}

	email, _ := raw["email"].(string)
	email = strings.ToLower(strings.TrimSpace(email))
	if email == "" {
		return nil, fmt.Errorf("missing email claim in %s", source)
	}

	name, _ := raw["name"].(string)
	picture, _ := raw["picture"].(string)

	return &GoogleIdentity{
		Sub:           sub,
		Email:         email,
		EmailVerified: emailVerified,
		Name:          strings.TrimSpace(name),
		Picture:       strings.TrimSpace(picture),
	}, nil
}

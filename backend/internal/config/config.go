package config

import (
	"errors"
	"fmt"
	"os"
	"strconv"
	"strings"
)

const MinJWTSecretLength = 32

type Config struct {
	Port               string
	DBHost             string
	DBPort             string
	DBUser             string
	DBPassword         string
	DBName             string
	DBSSLMode          string
	DBConnectTimeout   int
	JWTSecret          string
	CORSAllowedOrigins []string
	RedisHost          string
	RedisPort          string
	GeminiAPIKey       string
	GeminiModel        string
	GeminiTimeoutSecs  int
	GoogleProjectID    string
	GoogleProjectName  string
	GoogleWebClientID  string
}

func LoadConfig() (*Config, error) {
	jwtSecret := strings.TrimSpace(os.Getenv("JWT_SECRET"))
	if len(jwtSecret) < MinJWTSecretLength {
		return nil, fmt.Errorf("JWT_SECRET must be set and at least %d characters", MinJWTSecretLength)
	}

	dbPassword := os.Getenv("DB_PASSWORD")
	if dbPassword == "" {
		return nil, errors.New("DB_PASSWORD must be set")
	}

	dbSSLMode := strings.TrimSpace(getEnv("DB_SSLMODE", "require"))
	switch dbSSLMode {
	case "disable", "allow", "prefer", "require", "verify-ca", "verify-full":
	default:
		return nil, fmt.Errorf("invalid DB_SSLMODE %q", dbSSLMode)
	}

	connectTimeout := 5
	if rawTimeout := strings.TrimSpace(os.Getenv("DB_CONNECT_TIMEOUT")); rawTimeout != "" {
		parsed, err := strconv.Atoi(rawTimeout)
		if err != nil || parsed <= 0 {
			return nil, fmt.Errorf("DB_CONNECT_TIMEOUT must be a positive integer, got %q", rawTimeout)
		}
		connectTimeout = parsed
	}

	return &Config{
		Port:               getEnv("PORT", "8080"),
		DBHost:             getEnv("DB_HOST", "localhost"),
		DBPort:             getEnv("DB_PORT", "5432"),
		DBUser:             getEnv("DB_USER", "postgres"),
		DBPassword:         dbPassword,
		DBName:             getEnv("DB_NAME", "performax_db"),
		DBSSLMode:          dbSSLMode,
		DBConnectTimeout:   connectTimeout,
		JWTSecret:          jwtSecret,
		CORSAllowedOrigins: parseCSV(os.Getenv("CORS_ALLOWED_ORIGINS")),
		RedisHost:          getEnv("REDIS_HOST", "localhost"),
		RedisPort:          getEnv("REDIS_PORT", "6379"),
		GeminiAPIKey:       getEnv("GEMINI_API_KEY", ""),
		GeminiModel:        getEnv("GEMINI_MODEL", "gemini-3.8-flash"),
		GeminiTimeoutSecs:  30,
		GoogleProjectID:    getEnv("GOOGLE_PROJECT_ID", "758111098264"),
		GoogleProjectName:  getEnv("GOOGLE_PROJECT_NAME", "performx"),
		GoogleWebClientID:  getEnv("GOOGLE_WEB_CLIENT_ID", ""),
	}, nil
}

func getEnv(key, fallback string) string {
	if value, exists := os.LookupEnv(key); exists && strings.TrimSpace(value) != "" {
		return value
	}
	return fallback
}

func parseCSV(raw string) []string {
	if strings.TrimSpace(raw) == "" {
		return nil
	}
	parts := strings.Split(raw, ",")
	result := make([]string, 0, len(parts))
	for _, part := range parts {
		trimmed := strings.TrimSpace(part)
		if trimmed != "" {
			result = append(result, trimmed)
		}
	}
	return result
}

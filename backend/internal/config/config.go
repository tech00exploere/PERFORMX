package config

import (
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
	MongoDBURI         string
	MongoDBName        string
	MongoTimeoutSecs   int
	JWTSecret          string
	CORSAllowedOrigins []string
	RedisHost          string
	RedisPort          string
	GeminiAPIKey       string
	GeminiModel        string
	GeminiTimeoutSecs  int
	GoogleProjectID        string
	GoogleProjectName      string
	GoogleWebClientID      string
	GoogleAllowedClientIDs []string
}

func loadDotEnvFile() {
	paths := []string{".env", "../.env", "backend/.env"}
	for _, p := range paths {
		data, err := os.ReadFile(p)
		if err != nil {
			continue
		}
		lines := strings.Split(string(data), "\n")
		for _, line := range lines {
			line = strings.TrimSpace(line)
			if line == "" || strings.HasPrefix(line, "#") {
				continue
			}
			parts := strings.SplitN(line, "=", 2)
			if len(parts) == 2 {
				key := strings.TrimSpace(parts[0])
				val := strings.TrimSpace(parts[1])
				if _, exists := os.LookupEnv(key); !exists {
					os.Setenv(key, val)
				}
			}
		}
		break
	}
}

func LoadConfig() (*Config, error) {
	loadDotEnvFile()

	jwtSecret := strings.TrimSpace(os.Getenv("JWT_SECRET"))
	if len(jwtSecret) < MinJWTSecretLength {
		return nil, fmt.Errorf("JWT_SECRET must be set and at least %d characters", MinJWTSecretLength)
	}

	mongoURI := strings.TrimSpace(getEnv("MONGODB_URI", "mongodb://localhost:27017"))
	mongoName := strings.TrimSpace(getEnv("MONGODB_NAME", "performax_db"))

	mongoTimeoutSecs := 30
	if rawTimeout := strings.TrimSpace(os.Getenv("MONGO_TIMEOUT_SECS")); rawTimeout != "" {
		parsed, err := strconv.Atoi(rawTimeout)
		if err != nil || parsed <= 0 {
			return nil, fmt.Errorf("MONGO_TIMEOUT_SECS must be a positive integer, got %q", rawTimeout)
		}
		mongoTimeoutSecs = parsed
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

	googleWebClientID := strings.TrimSpace(getEnv("GOOGLE_WEB_CLIENT_ID", ""))
	googleAllowedClientIDs := mergeUniqueStrings(
		parseCSV(os.Getenv("GOOGLE_ALLOWED_CLIENT_IDS")),
		googleWebClientID,
	)

	return &Config{
		Port:                   getEnv("PORT", "8080"),
		DBHost:                 getEnv("DB_HOST", "localhost"),
		DBPort:                 getEnv("DB_PORT", "5432"),
		DBUser:                 getEnv("DB_USER", "postgres"),
		DBPassword:             os.Getenv("DB_PASSWORD"),
		DBName:                 getEnv("DB_NAME", "performax_db"),
		DBSSLMode:              dbSSLMode,
		DBConnectTimeout:       connectTimeout,
		MongoDBURI:             mongoURI,
		MongoDBName:            mongoName,
		MongoTimeoutSecs:       mongoTimeoutSecs,
		JWTSecret:              jwtSecret,
		CORSAllowedOrigins:     parseCSV(os.Getenv("CORS_ALLOWED_ORIGINS")),
		RedisHost:              getEnv("REDIS_HOST", "localhost"),
		RedisPort:              getEnv("REDIS_PORT", "6379"),
		GeminiAPIKey:           getEnv("GEMINI_API_KEY", ""),
		GeminiModel:            getEnv("GEMINI_MODEL", "gemini-3.8-flash"),
		GeminiTimeoutSecs:      30,
		GoogleProjectID:        getEnv("GOOGLE_PROJECT_ID", "758111098264"),
		GoogleProjectName:      getEnv("GOOGLE_PROJECT_NAME", "performx"),
		GoogleWebClientID:      googleWebClientID,
		GoogleAllowedClientIDs: googleAllowedClientIDs,
	}, nil
}

func mergeUniqueStrings(values []string, extra ...string) []string {
	seen := make(map[string]struct{}, len(values)+len(extra))
	merged := make([]string, 0, len(values)+len(extra))
	for _, candidate := range append(values, extra...) {
		trimmed := strings.TrimSpace(candidate)
		if trimmed == "" {
			continue
		}
		if _, exists := seen[trimmed]; exists {
			continue
		}
		seen[trimmed] = struct{}{}
		merged = append(merged, trimmed)
	}
	if len(merged) == 0 {
		return nil
	}
	return merged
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

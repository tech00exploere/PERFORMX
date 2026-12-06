package database

import (
	"errors"
	"fmt"
	"log"
	"strings"
	"time"

	"performax/backend/internal/config"
	"performax/backend/internal/models"

	"gorm.io/driver/postgres"
	"gorm.io/gorm"
	"gorm.io/gorm/logger"
)

// ConnectDB establishes a single-attempt PostgreSQL connection and runs migrations.
func ConnectDB(cfg *config.Config) (*gorm.DB, error) {
	return ConnectDBWithRetry(cfg, 1, 0)
}

// ConnectDBWithRetry retries connecting to PostgreSQL up to maxAttempts times.
func ConnectDBWithRetry(cfg *config.Config, maxAttempts int, retryDelay time.Duration) (*gorm.DB, error) {
	if cfg == nil {
		return nil, errors.New("config is required")
	}
	if maxAttempts < 1 {
		maxAttempts = 1
	}

	dsn := BuildDSN(cfg)
	var lastErr error

	for attempt := 1; attempt <= maxAttempts; attempt++ {
		db, err := openAndMigrate(dsn)
		if err == nil {
			log.Println("Database connection and schema migration completed successfully.")
			return db, nil
		}
		lastErr = err
		if attempt < maxAttempts {
			log.Printf("Database connection attempt %d/%d failed: %v. Retrying in %s...", attempt, maxAttempts, err, retryDelay)
			time.Sleep(retryDelay)
		}
	}

	return nil, fmt.Errorf("failed to connect to PostgreSQL after %d attempt(s): %w", maxAttempts, lastErr)
}

func openAndMigrate(dsn string) (*gorm.DB, error) {
	db, err := gorm.Open(postgres.Open(dsn), &gorm.Config{
		Logger:         logger.Default.LogMode(logger.Info),
		TranslateError: true,
	})
	if err != nil {
		return nil, err
	}

	sqlDB, err := db.DB()
	if err != nil {
		return nil, err
	}

	if err := sqlDB.Ping(); err != nil {
		_ = sqlDB.Close()
		return nil, err
	}

	if err := Migrate(db); err != nil {
		_ = sqlDB.Close()
		return nil, fmt.Errorf("database schema migration error: %w", err)
	}

	return db, nil
}

// BuildDSN constructs a PostgreSQL DSN with explicit SSL mode and connect timeout.
func BuildDSN(cfg *config.Config) string {
	timeout := cfg.DBConnectTimeout
	if timeout <= 0 {
		timeout = 5
	}
	sslMode := cfg.DBSSLMode
	if sslMode == "" {
		sslMode = "require"
	}

	return fmt.Sprintf(
		"host=%s user=%s password=%s dbname=%s port=%s sslmode=%s connect_timeout=%d TimeZone=UTC",
		quoteDSNValue(cfg.DBHost),
		quoteDSNValue(cfg.DBUser),
		quoteDSNValue(cfg.DBPassword),
		quoteDSNValue(cfg.DBName),
		quoteDSNValue(cfg.DBPort),
		quoteDSNValue(sslMode),
		timeout,
	)
}

func quoteDSNValue(v string) string {
	escaped := strings.ReplaceAll(v, `\`, `\\`)
	escaped = strings.ReplaceAll(escaped, `'`, `\'`)
	return "'" + escaped + "'"
}

// Migrate runs AutoMigrate for all application schemas.
func Migrate(db *gorm.DB) error {
	return db.AutoMigrate(
		&models.User{},
		&models.Goal{},
		&models.FocusSession{},
		&models.AttendanceCategory{},
		&models.AttendanceLog{},
		&models.Tracker{},
		&models.RecurringSchedule{},
		&models.DailyOccurrence{},
		&models.ActivityEntry{},
		&models.ReminderSetting{},
	)
}

package database

import (
	"fmt"
	"log"

	"performax/backend/internal/config"
	"performax/backend/internal/models"

	"gorm.io/driver/postgres"
	"gorm.io/gorm"
	"gorm.io/gorm/logger"
)

var DB *gorm.DB

func ConnectDB(cfg *config.Config) *gorm.DB {
	dsn := fmt.Sprintf(
		"host=%s user=%s password=%s dbname=%s port=%s sslmode=disable TimeZone=UTC",
		cfg.DBHost, cfg.DBUser, cfg.DBPassword, cfg.DBName, cfg.DBPort,
	)

	db, err := gorm.Open(postgres.Open(dsn), &gorm.Config{
		Logger: logger.Default.LogMode(logger.Info),
	})
	if err != nil {
		log.Printf("Failed to connect to PostgreSQL database: %v. Running in mock/standalone mode.", err)
		return nil
	}

	log.Println("Database connection established successfully.")

	// Auto-Migrate Schemas
	err = db.AutoMigrate(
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
	if err != nil {
		log.Printf("Database schema migration error: %v", err)
	} else {
		log.Println("Database schema migration completed successfully.")
	}

	DB = db
	return db
}

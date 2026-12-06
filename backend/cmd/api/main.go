package main

import (
	"log"
	"time"
	_ "time/tzdata"

	"performax/backend/internal/config"
	"performax/backend/internal/database"
	"performax/backend/internal/router"
)

func main() {
	cfg, err := config.LoadConfig()
	if err != nil {
		log.Fatalf("Invalid configuration: %v", err)
	}

	db, err := database.ConnectDBWithRetry(cfg, 5, 2*time.Second)
	if err != nil {
		log.Fatalf("Database initialization failed: %v", err)
	}

	r := router.SetupRouter(cfg, db)

	log.Printf("PERFORMX Go REST API running on port :%s", cfg.Port)
	if err := r.Run(":" + cfg.Port); err != nil {
		log.Fatalf("Failed to start server: %v", err)
	}
}

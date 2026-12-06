package main

import (
	"log"

	"performax/backend/internal/config"
	"performax/backend/internal/database"
	"performax/backend/internal/router"
)

func main() {
	cfg := config.LoadConfig()

	// Connect to Database
	database.ConnectDB(cfg)

	// Router setup
	r := router.SetupRouter(cfg)

	log.Printf("🚀 PERFORMX Go REST API running on port :%s", cfg.Port)
	if err := r.Run(":" + cfg.Port); err != nil {
		log.Fatalf("Failed to start server: %v", err)
	}
}

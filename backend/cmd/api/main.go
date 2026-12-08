package main

import (
	"log"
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

	mongoDB, err := database.ConnectMongoDB(cfg)
	if err != nil {
		log.Fatalf("MongoDB initialization failed: %v", err)
	}

	r := router.SetupRouter(cfg, mongoDB)

	log.Printf("PERFORMX Go REST API running on port :%s", cfg.Port)
	if err := r.Run(":" + cfg.Port); err != nil {
		log.Fatalf("Failed to start server: %v", err)
	}
}

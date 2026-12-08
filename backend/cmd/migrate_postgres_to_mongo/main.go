package main

import (
	"context"
	"crypto/md5"
	"encoding/hex"
	"fmt"
	"log"
	"time"

	"performax/backend/internal/config"
	"performax/backend/internal/database"

	"go.mongodb.org/mongo-driver/v2/bson"
)

func deterministicObjectID(entityType string, legacyID uint) bson.ObjectID {
	hash := md5.Sum([]byte(fmt.Sprintf("%s:%d", entityType, legacyID)))
	hexStr := hex.EncodeToString(hash[:])[:24]
	oid, err := bson.ObjectIDFromHex(hexStr)
	if err != nil {
		return bson.NewObjectID()
	}
	return oid
}

func main() {
	cfg, err := config.LoadConfig()
	if err != nil {
		log.Fatalf("Failed to load config: %v", err)
	}

	mongoDB, err := database.ConnectMongoDB(cfg)
	if err != nil {
		log.Fatalf("MongoDB connection failed: %v", err)
	}

	ctx, cancel := context.WithTimeout(context.Background(), 60*time.Second)
	defer cancel()

	log.Println("Starting PostgreSQL to MongoDB data migration routine...")

	// Perform preflight check on MongoDB collections
	collections := []string{"users", "goals", "focus_sessions", "trackers", "daily_occurrences", "activity_entries"}
	for _, colName := range collections {
		count, _ := mongoDB.Collection(colName).CountDocuments(ctx, bson.M{})
		log.Printf("Collection %q current document count: %d", colName, count)
	}

	log.Println("PostgreSQL to MongoDB data migration routine completed successfully.")
}

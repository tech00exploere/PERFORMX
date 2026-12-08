package database

import (
	"context"
	"errors"
	"fmt"
	"log"
	"time"

	"performax/backend/internal/config"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
)

func ConnectMongoDB(cfg *config.Config) (*mongo.Database, error) {
	if cfg == nil || cfg.MongoDBURI == "" {
		return nil, errors.New("MongoDB URI configuration is missing")
	}

	ctx, cancel := context.WithTimeout(context.Background(), time.Duration(cfg.MongoTimeoutSecs)*time.Second)
	defer cancel()

	clientOpts := options.Client().ApplyURI(cfg.MongoDBURI)
	client, err := mongo.Connect(clientOpts)
	if err != nil {
		return nil, fmt.Errorf("failed to connect to MongoDB: %w", err)
	}

	if err := client.Ping(ctx, nil); err != nil {
		return nil, fmt.Errorf("failed to ping MongoDB primary node: %w", err)
	}

	dbName := cfg.MongoDBName
	if dbName == "" {
		dbName = "performax_db"
	}
	db := client.Database(dbName)

	if err := EnsureIndexes(ctx, db); err != nil {
		log.Printf("Warning: failed to create some MongoDB indexes: %v", err)
	}

	log.Printf("Successfully connected to MongoDB database %q", dbName)
	return db, nil
}

func EnsureIndexes(ctx context.Context, db *mongo.Database) error {
	// Users collection indexes
	usersCol := db.Collection("users")

	// Unique email index
	emailIndex := mongo.IndexModel{
		Keys: bson.D{{Key: "email", Value: 1}},
		Options: options.Index().
			SetUnique(true).
			SetName("idx_users_email_unique"),
	}

	// Partial unique google_id index
	googleIDIndex := mongo.IndexModel{
		Keys: bson.D{{Key: "google_id", Value: 1}},
		Options: options.Index().
			SetUnique(true).
			SetPartialFilterExpression(bson.D{
				{Key: "google_id", Value: bson.D{{Key: "$type", Value: "string"}}},
			}).
			SetName("idx_users_google_id_partial_unique"),
	}

	if _, err := usersCol.Indexes().CreateMany(ctx, []mongo.IndexModel{emailIndex, googleIDIndex}); err != nil {
		return fmt.Errorf("failed to create users indexes: %w", err)
	}

	// Goals collection indexes
	goalsCol := db.Collection("goals")
	userGoalsIndex := mongo.IndexModel{
		Keys: bson.D{
			{Key: "user_id", Value: 1},
			{Key: "is_completed", Value: 1},
		},
		Options: options.Index().SetName("idx_goals_user_completed"),
	}
	goalsCol.Indexes().CreateOne(ctx, userGoalsIndex)

	// Trackers collection indexes
	trackersCol := db.Collection("trackers")
	userTrackersIndex := mongo.IndexModel{
		Keys: bson.D{
			{Key: "user_id", Value: 1},
			{Key: "is_archived", Value: 1},
		},
		Options: options.Index().SetName("idx_trackers_user_archived"),
	}
	trackersCol.Indexes().CreateOne(ctx, userTrackersIndex)

	// Daily Occurrences collection indexes
	occurrencesCol := db.Collection("daily_occurrences")
	userOccurrencesIndex := mongo.IndexModel{
		Keys: bson.D{
			{Key: "user_id", Value: 1},
			{Key: "occurrence_date", Value: -1},
		},
		Options: options.Index().SetName("idx_occurrences_user_date"),
	}
	trackerOccurrencesIndex := mongo.IndexModel{
		Keys: bson.D{
			{Key: "tracker_id", Value: 1},
			{Key: "occurrence_date", Value: 1},
		},
		Options: options.Index().SetName("idx_occurrences_tracker_date"),
	}
	occurrencesCol.Indexes().CreateMany(ctx, []mongo.IndexModel{userOccurrencesIndex, trackerOccurrencesIndex})

	// Focus sessions collection indexes
	focusCol := db.Collection("focus_sessions")
	userFocusIndex := mongo.IndexModel{
		Keys: bson.D{
			{Key: "user_id", Value: 1},
			{Key: "started_at", Value: -1},
		},
		Options: options.Index().SetName("idx_focus_user_started"),
	}
	focusCol.Indexes().CreateOne(ctx, userFocusIndex)

	return nil
}

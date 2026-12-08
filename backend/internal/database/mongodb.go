package database

import (
	"context"
	"errors"
	"fmt"
	"log"
	"strings"
	"time"

	"performax/backend/internal/config"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
)

// ConnectMongoDB establishes a verified connection to MongoDB and ensures collection indexes exist.
func ConnectMongoDB(cfg *config.Config) (*mongo.Database, error) {
	if cfg == nil || strings.TrimSpace(cfg.MongoDBURI) == "" {
		return nil, errors.New("MongoDB URI configuration is missing")
	}

	timeoutSecs := cfg.MongoTimeoutSecs
	if timeoutSecs <= 0 {
		timeoutSecs = 10
	}

	ctx, cancel := context.WithTimeout(context.Background(), time.Duration(timeoutSecs)*time.Second)
	defer cancel()

	clientOpts := options.Client().
		ApplyURI(strings.TrimSpace(cfg.MongoDBURI)).
		SetConnectTimeout(time.Duration(timeoutSecs) * time.Second).
		SetServerSelectionTimeout(time.Duration(timeoutSecs) * time.Second)

	client, err := mongo.Connect(clientOpts)
	if err != nil {
		return nil, fmt.Errorf("failed to create MongoDB client: %w", err)
	}

	if err := client.Ping(ctx, nil); err != nil {
		_ = client.Disconnect(context.Background())
		return nil, fmt.Errorf("failed to ping MongoDB: %w", err)
	}

	dbName := strings.TrimSpace(cfg.MongoDBName)
	if dbName == "" {
		dbName = "performax_db"
	}
	db := client.Database(dbName)

	if err := EnsureIndexes(ctx, db); err != nil {
		_ = client.Disconnect(context.Background())
		return nil, fmt.Errorf("failed to ensure MongoDB indexes: %w", err)
	}

	log.Printf("Successfully connected to MongoDB database %q", dbName)
	return db, nil
}

// PingMongoDB checks whether the configured MongoDB instance responds to ping.
func PingMongoDB(ctx context.Context, db *mongo.Database) error {
	if db == nil || db.Client() == nil {
		return errors.New("MongoDB database connection is nil")
	}
	return db.Client().Ping(ctx, nil)
}

// EnsureIndexes creates required unique and query indexes across all MongoDB collections.
func EnsureIndexes(ctx context.Context, db *mongo.Database) error {
	if db == nil {
		return errors.New("MongoDB database is nil")
	}

	usersCol := db.Collection("users")
	if _, err := usersCol.Indexes().CreateMany(ctx, []mongo.IndexModel{
		{
			Keys: bson.D{{Key: "email", Value: 1}},
			Options: options.Index().
				SetUnique(true).
				SetName("idx_users_email_unique"),
		},
		{
			Keys: bson.D{{Key: "google_id", Value: 1}},
			Options: options.Index().
				SetUnique(true).
				SetPartialFilterExpression(bson.D{
					{Key: "google_id", Value: bson.D{{Key: "$type", Value: "string"}}},
				}).
				SetName("idx_users_google_id_partial_unique"),
		},
	}); err != nil {
		return fmt.Errorf("failed to create users indexes: %w", err)
	}

	goalsCol := db.Collection("goals")
	if _, err := goalsCol.Indexes().CreateOne(ctx, mongo.IndexModel{
		Keys: bson.D{
			{Key: "user_id", Value: 1},
			{Key: "is_completed", Value: 1},
		},
		Options: options.Index().SetName("idx_goals_user_completed"),
	}); err != nil {
		return fmt.Errorf("failed to create goals indexes: %w", err)
	}

	trackersCol := db.Collection("trackers")
	if _, err := trackersCol.Indexes().CreateOne(ctx, mongo.IndexModel{
		Keys: bson.D{
			{Key: "user_id", Value: 1},
			{Key: "is_archived", Value: 1},
		},
		Options: options.Index().SetName("idx_trackers_user_archived"),
	}); err != nil {
		return fmt.Errorf("failed to create trackers indexes: %w", err)
	}

	occurrencesCol := db.Collection("daily_occurrences")
	if _, err := occurrencesCol.Indexes().CreateMany(ctx, []mongo.IndexModel{
		{
			Keys: bson.D{
				{Key: "user_id", Value: 1},
				{Key: "occurrence_date", Value: -1},
			},
			Options: options.Index().SetName("idx_occurrences_user_date"),
		},
		{
			Keys: bson.D{
				{Key: "tracker_id", Value: 1},
				{Key: "schedule_id", Value: 1},
				{Key: "occurrence_date", Value: 1},
			},
			Options: options.Index().
				SetUnique(true).
				SetName("idx_occurrences_tracker_schedule_date_unique"),
		},
	}); err != nil {
		return fmt.Errorf("failed to create daily_occurrences indexes: %w", err)
	}

	entriesCol := db.Collection("activity_entries")
	if _, err := entriesCol.Indexes().CreateMany(ctx, []mongo.IndexModel{
		{
			Keys: bson.D{
				{Key: "occurrence_id", Value: 1},
				{Key: "created_at", Value: 1},
			},
			Options: options.Index().SetName("idx_entries_occurrence_created"),
		},
		{
			Keys: bson.D{
				{Key: "user_id", Value: 1},
				{Key: "created_at", Value: -1},
			},
			Options: options.Index().SetName("idx_entries_user_created"),
		},
	}); err != nil {
		return fmt.Errorf("failed to create activity_entries indexes: %w", err)
	}

	focusCol := db.Collection("focus_sessions")
	if _, err := focusCol.Indexes().CreateOne(ctx, mongo.IndexModel{
		Keys: bson.D{
			{Key: "user_id", Value: 1},
			{Key: "completed_at", Value: -1},
		},
		Options: options.Index().SetName("idx_focus_user_completed"),
	}); err != nil {
		return fmt.Errorf("failed to create focus_sessions indexes: %w", err)
	}

	return nil
}

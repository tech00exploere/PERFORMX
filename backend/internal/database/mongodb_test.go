package database

import (
	"context"
	"net"
	"os"
	"strings"
	"testing"
	"time"

	"performax/backend/internal/config"
)

func TestConnectMongoDB_UnreachableReturnsError(t *testing.T) {
	if _, err := ConnectMongoDB(nil); err == nil {
		t.Fatal("expected error for nil config")
	}
	if _, err := ConnectMongoDB(&config.Config{MongoDBURI: "   "}); err == nil {
		t.Fatal("expected error for blank MongoDBURI")
	}

	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatalf("failed to allocate ephemeral port: %v", err)
	}
	addr := ln.Addr().String()
	_ = ln.Close()

	cfg := &config.Config{
		MongoDBURI:       "mongodb://" + addr,
		MongoDBName:      "performax_test",
		MongoTimeoutSecs: 1,
	}

	db, connErr := ConnectMongoDB(cfg)
	if connErr == nil {
		if db != nil && db.Client() != nil {
			_ = db.Client().Disconnect(context.Background())
		}
		t.Fatal("expected error connecting to closed port, got nil")
	}
	if db != nil {
		t.Fatal("expected nil *mongo.Database when connection fails")
	}
}

func TestPingMongoDB_NilSafety(t *testing.T) {
	if err := PingMongoDB(context.Background(), nil); err == nil {
		t.Fatal("expected error when pinging nil database")
	}
}

func TestConnectMongoDB_Integration(t *testing.T) {
	uri := strings.TrimSpace(os.Getenv("TEST_MONGODB_URI"))
	if uri == "" {
		t.Skip("TEST_MONGODB_URI is not set; skipping MongoDB integration test")
	}

	cfg := &config.Config{
		MongoDBURI:       uri,
		MongoDBName:      "performax_test_db",
		MongoTimeoutSecs: 10,
	}

	db, err := ConnectMongoDB(cfg)
	if err != nil {
		t.Fatalf("expected successful MongoDB connection, got: %v", err)
	}
	defer func() {
		ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
		defer cancel()
		_ = db.Drop(ctx)
		_ = db.Client().Disconnect(ctx)
	}()

	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	if err := PingMongoDB(ctx, db); err != nil {
		t.Fatalf("expected MongoDB ping to succeed, got: %v", err)
	}

	for _, colName := range []string{"users", "goals", "trackers", "daily_occurrences", "activity_entries", "focus_sessions"} {
		specs, err := db.Collection(colName).Indexes().ListSpecifications(ctx)
		if err != nil {
			t.Fatalf("failed to list indexes for %s: %v", colName, err)
		}
		if len(specs) < 2 {
			t.Fatalf("expected custom index on %s in addition to _id_, got %d", colName, len(specs))
		}
	}
}

package database

import (
	"net"
	"strings"
	"testing"

	"performax/backend/internal/config"
)

func TestBuildDSN(t *testing.T) {
	cfg := &config.Config{
		DBHost:           "localhost",
		DBPort:           "5432",
		DBUser:           "postgres",
		DBPassword:       "p'ass\\word",
		DBName:           "performax_db",
		DBSSLMode:        "disable",
		DBConnectTimeout: 3,
	}

	dsn := BuildDSN(cfg)
	if !strings.Contains(dsn, "sslmode='disable'") {
		t.Fatalf("expected sslmode in DSN, got %s", dsn)
	}
	if !strings.Contains(dsn, "connect_timeout=3") {
		t.Fatalf("expected connect_timeout=3 in DSN, got %s", dsn)
	}
	if !strings.Contains(dsn, `password='p\'ass\\word'`) {
		t.Fatalf("expected escaped password in DSN, got %s", dsn)
	}
}

func TestConnectDB_UnreachableReturnsError(t *testing.T) {
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatalf("failed to allocate ephemeral port: %v", err)
	}
	_, port, splitErr := net.SplitHostPort(ln.Addr().String())
	_ = ln.Close()
	if splitErr != nil {
		t.Fatalf("failed to parse ephemeral port: %v", splitErr)
	}

	cfg := &config.Config{
		DBHost:           "127.0.0.1",
		DBPort:           port,
		DBUser:           "postgres",
		DBPassword:       "secret",
		DBName:           "performax_db",
		DBSSLMode:        "disable",
		DBConnectTimeout: 1,
	}

	db, err := ConnectDB(cfg)
	if err == nil {
		t.Fatal("expected error connecting to closed port, got nil")
	}
	if db != nil {
		t.Fatal("expected nil *gorm.DB when connection fails")
	}
}

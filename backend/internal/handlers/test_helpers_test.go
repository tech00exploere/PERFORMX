package handlers

import (
	"bytes"
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"strings"
	"testing"
	"time"

	"performax/backend/internal/config"
	"performax/backend/internal/database"
	"performax/backend/internal/middleware"
	"performax/backend/internal/models"
	"performax/backend/internal/repositories"
	mongorepo "performax/backend/internal/repositories/mongodb"

	"github.com/gin-gonic/gin"
	"github.com/golang-jwt/jwt/v5"
	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
)

func testHandlerConfig() *config.Config {
	return &config.Config{
		JWTSecret:        strings.Repeat("t", config.MinJWTSecretLength),
		MongoTimeoutSecs: 10,
	}
}

func setupTestAPIRouter(cfg *config.Config) *gin.Engine {
	return setupTestAPIRouterWithDB(cfg, nil)
}

func setupTestAPIRouterWithDB(cfg *config.Config, db *mongo.Database) *gin.Engine {
	var userRepo repositories.UserRepository
	if db != nil {
		userRepo = mongorepo.NewUserRepository(db)
	}
	return setupTestAPIRouterWithAuthHandler(cfg, db, NewAuthHandler(cfg, userRepo))
}

func setupTestAPIRouterWithAuthHandler(cfg *config.Config, db *mongo.Database, authHandler *AuthHandler) *gin.Engine {
	gin.SetMode(gin.TestMode)
	r := gin.New()

	var (
		userRepo  repositories.UserRepository
		goalRepo  repositories.GoalRepository
		focusRepo repositories.FocusRepository
		trackRepo repositories.TrackRepository
	)
	if db != nil {
		userRepo = mongorepo.NewUserRepository(db)
		goalRepo = mongorepo.NewGoalRepository(db)
		focusRepo = mongorepo.NewFocusRepository(db)
		trackRepo = mongorepo.NewTrackRepository(db)
	}
	if authHandler == nil {
		authHandler = NewAuthHandler(cfg, userRepo)
	}

	goalsHandler := NewGoalsHandler(goalRepo)
	focusHandler := NewFocusHandler(focusRepo)
	analyticsHandler := NewAnalyticsHandler(goalRepo, focusRepo, trackRepo)
	trackHandler := NewTrackHandler(trackRepo)
	aiAgentHandler := NewAIAgentHandler(cfg, goalRepo, focusRepo, trackRepo)

	api := r.Group("/api/v1")
	{
		auth := api.Group("/auth")
		{
			auth.POST("/signup", authHandler.Signup)
			auth.POST("/login", authHandler.Login)
			auth.POST("/google", authHandler.GoogleAuth)
		}

		protected := api.Group("")
		protected.Use(middleware.AuthMiddleware(cfg))
		{
			protected.GET("/goals", goalsHandler.GetGoals)
			protected.POST("/goals", goalsHandler.CreateGoal)
			protected.PATCH("/goals/:id/increment", goalsHandler.IncrementProgress)
			protected.DELETE("/goals/:id", goalsHandler.DeleteGoal)

			protected.GET("/focus", focusHandler.GetSessions)
			protected.POST("/focus", focusHandler.LogSession)

			track := protected.Group("/track")
			{
				track.GET("/trackers", trackHandler.GetTrackers)
				track.POST("/trackers", trackHandler.CreateTracker)
				track.DELETE("/trackers/:id", trackHandler.ArchiveTracker)
				track.GET("/today", trackHandler.GetTodayActivities)
				track.POST("/log", trackHandler.LogActivityEntry)
				track.POST("/checkin", trackHandler.CheckInCheckOut)
				track.GET("/summary", trackHandler.GetTrackSummary)
				track.GET("/history", trackHandler.GetTrackerHistory)
			}

			ai := protected.Group("/ai")
			{
				ai.POST("/agent", aiAgentHandler.QueryAgent)
				ai.GET("/context", aiAgentHandler.GetRAGContext)
			}

			protected.GET("/analytics/summary", analyticsHandler.GetAnalyticsSummary)
		}
	}

	return r
}

func openTestMongoDB(t *testing.T) *mongo.Database {
	t.Helper()

	uri := strings.TrimSpace(os.Getenv("TEST_MONGODB_URI"))
	if uri == "" {
		t.Skip("TEST_MONGODB_URI is not set; skipping MongoDB integration test")
	}

	cfg := &config.Config{
		MongoDBURI:       uri,
		MongoDBName:      "performax_handlers_test",
		MongoTimeoutSecs: 10,
	}

	db, err := database.ConnectMongoDB(cfg)
	if err != nil {
		t.Fatalf("failed to connect to TEST_MONGODB_URI: %v", err)
	}

	t.Cleanup(func() {
		ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
		defer cancel()
		_ = db.Drop(ctx)
		if db.Client() != nil {
			_ = db.Client().Disconnect(ctx)
		}
	})

	truncateMongoCollections(t, db)
	return db
}

func truncateMongoCollections(t *testing.T, db *mongo.Database) {
	t.Helper()
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()

	for _, col := range []string{"users", "goals", "focus_sessions", "trackers", "daily_occurrences", "activity_entries"} {
		if _, err := db.Collection(col).DeleteMany(ctx, bson.M{}); err != nil {
			t.Fatalf("failed to clear collection %s: %v", col, err)
		}
	}
}

func testTokenForUser(t *testing.T, secret string, userID bson.ObjectID) string {
	t.Helper()
	token := jwt.NewWithClaims(jwt.SigningMethodHS256, middleware.AuthClaims{
		UserID: userID.Hex(),
		RegisteredClaims: jwt.RegisteredClaims{
			ExpiresAt: jwt.NewNumericDate(time.Now().Add(time.Hour)),
		},
	})
	signed, err := token.SignedString([]byte(secret))
	if err != nil {
		t.Fatalf("failed to sign token: %v", err)
	}
	return signed
}

func signupTestUser(t *testing.T, r *gin.Engine, name, email, password string) (bson.ObjectID, string) {
	t.Helper()
	w := performJSONRequest(r, http.MethodPost, "/api/v1/auth/signup", "", map[string]string{
		"name":     name,
		"email":    email,
		"password": password,
	})
	if w.Code != http.StatusCreated {
		t.Fatalf("expected 201 on signup for %s, got %d (%s)", email, w.Code, w.Body.String())
	}

	var resp models.AuthResponse
	if err := json.Unmarshal(w.Body.Bytes(), &resp); err != nil {
		t.Fatalf("failed to parse signup response: %v", err)
	}
	if resp.Token == "" || resp.User.ID.IsZero() {
		t.Fatalf("expected non-empty token and user ObjectID in signup response")
	}
	return resp.User.ID, resp.Token
}

func performJSONRequest(r *gin.Engine, method, path, token string, body interface{}) *httptest.ResponseRecorder {
	var reader *bytes.Reader
	if body != nil {
		raw, _ := json.Marshal(body)
		reader = bytes.NewReader(raw)
	} else {
		reader = bytes.NewReader(nil)
	}

	req := httptest.NewRequest(method, path, reader)
	req.Header.Set("Content-Type", "application/json")
	if token != "" {
		req.Header.Set("Authorization", "Bearer "+token)
	}

	w := httptest.NewRecorder()
	r.ServeHTTP(w, req)
	return w
}

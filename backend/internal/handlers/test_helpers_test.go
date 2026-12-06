package handlers

import (
	"bytes"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"strings"
	"testing"

	"performax/backend/internal/config"
	"performax/backend/internal/database"
	"performax/backend/internal/middleware"
	"performax/backend/internal/models"

	"github.com/gin-gonic/gin"
	"gorm.io/driver/postgres"
	"gorm.io/gorm"
	"gorm.io/gorm/logger"
)

func testHandlerConfig() *config.Config {
	return &config.Config{
		JWTSecret: strings.Repeat("t", config.MinJWTSecretLength),
	}
}

func setupTestAPIRouter(cfg *config.Config, db *gorm.DB) *gin.Engine {
	gin.SetMode(gin.TestMode)
	r := gin.New()

	authHandler := NewAuthHandler(cfg, db)
	goalsHandler := NewGoalsHandler(db)
	focusHandler := NewFocusHandler(db)
	attendanceHandler := NewAttendanceHandler(db)
	analyticsHandler := NewAnalyticsHandler(db)
	trackHandler := NewTrackHandler(db)

	api := r.Group("/api/v1")
	{
		auth := api.Group("/auth")
		{
			auth.POST("/signup", authHandler.Signup)
			auth.POST("/login", authHandler.Login)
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

			protected.GET("/attendance/categories", attendanceHandler.GetCategories)
			protected.POST("/attendance/categories", attendanceHandler.CreateCategory)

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

			protected.GET("/analytics/summary", analyticsHandler.GetAnalyticsSummary)
		}
	}

	return r
}

func openTestPostgresDB(t *testing.T) *gorm.DB {
	t.Helper()

	dsn := strings.TrimSpace(os.Getenv("TEST_DATABASE_URL"))
	if dsn == "" {
		t.Skip("TEST_DATABASE_URL is not set; skipping PostgreSQL integration test")
	}

	db, err := gorm.Open(postgres.Open(dsn), &gorm.Config{
		Logger:         logger.Default.LogMode(logger.Silent),
		TranslateError: true,
	})
	if err != nil {
		t.Fatalf("failed to connect to TEST_DATABASE_URL: %v", err)
	}

	sqlDB, err := db.DB()
	if err != nil {
		t.Fatalf("failed to obtain underlying sql.DB: %v", err)
	}
	t.Cleanup(func() {
		_ = sqlDB.Close()
	})

	if err := database.Migrate(db); err != nil {
		t.Fatalf("failed to migrate test database: %v", err)
	}

	truncateAllTables(t, db)
	return db
}

func truncateAllTables(t *testing.T, db *gorm.DB) {
	t.Helper()
	err := db.Exec(`TRUNCATE TABLE
		activity_entries,
		daily_occurrences,
		reminder_settings,
		recurring_schedules,
		trackers,
		attendance_logs,
		attendance_categories,
		focus_sessions,
		goals,
		users
		RESTART IDENTITY CASCADE`).Error
	if err != nil {
		t.Fatalf("failed to truncate tables: %v", err)
	}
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

func signupTestUser(t *testing.T, r *gin.Engine, name, email, password string) (uint, string) {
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
	if resp.Token == "" || resp.User.ID == 0 {
		t.Fatalf("expected non-empty token and user ID in signup response")
	}
	return resp.User.ID, resp.Token
}

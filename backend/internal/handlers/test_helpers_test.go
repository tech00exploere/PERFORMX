package handlers

import (
	"bytes"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"

	"performax/backend/internal/config"
	"performax/backend/internal/middleware"

	"github.com/gin-gonic/gin"
)

func testHandlerConfig() *config.Config {
	return &config.Config{
		JWTSecret: strings.Repeat("t", config.MinJWTSecretLength),
	}
}

func setupTestAPIRouter(cfg *config.Config) *gin.Engine {
	gin.SetMode(gin.TestMode)
	r := gin.New()

	authHandler := NewAuthHandler(cfg, nil)
	goalsHandler := NewGoalsHandler(nil)
	focusHandler := NewFocusHandler(nil)
	analyticsHandler := NewAnalyticsHandler(nil, nil, nil)
	trackHandler := NewTrackHandler(nil)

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

			protected.GET("/analytics/summary", analyticsHandler.GetAnalyticsSummary)
		}
	}

	return r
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

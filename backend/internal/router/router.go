package router

import (
	"context"
	"net/http"
	"strings"
	"time"

	"performax/backend/internal/config"
	"performax/backend/internal/database"
	"performax/backend/internal/handlers"
	"performax/backend/internal/middleware"
	"performax/backend/internal/repositories/mongodb"

	"github.com/gin-gonic/gin"
	"go.mongodb.org/mongo-driver/v2/mongo"
)

func SetupRouter(cfg *config.Config, db *mongo.Database) *gin.Engine {
	r := gin.Default()

	allowedOrigins := make(map[string]struct{}, len(cfg.CORSAllowedOrigins))
	for _, origin := range cfg.CORSAllowedOrigins {
		allowedOrigins[origin] = struct{}{}
	}

	r.Use(func(c *gin.Context) {
		origin := c.GetHeader("Origin")
		if origin != "" {
			c.Writer.Header().Add("Vary", "Origin")
			if isOriginAllowed(origin, allowedOrigins) {
				c.Writer.Header().Set("Access-Control-Allow-Origin", origin)
				c.Writer.Header().Set("Access-Control-Allow-Credentials", "true")
				c.Writer.Header().Set("Access-Control-Allow-Headers", "Content-Type, Content-Length, Accept-Encoding, X-CSRF-Token, Authorization, accept, origin, Cache-Control, X-Requested-With")
				c.Writer.Header().Set("Access-Control-Allow-Methods", "POST, OPTIONS, GET, PUT, PATCH, DELETE")
			} else if c.Request.Method == http.MethodOptions {
				c.AbortWithStatus(http.StatusForbidden)
				return
			}
		}

		if c.Request.Method == http.MethodOptions {
			c.AbortWithStatus(http.StatusNoContent)
			return
		}
		c.Next()
	})

	// Health Check (pings local/remote MongoDB when configured)
	r.GET("/health", func(c *gin.Context) {
		if db == nil {
			c.JSON(http.StatusOK, gin.H{
				"status":       "degraded",
				"app":          "PERFORMX REST API (MongoDB)",
				"version":      "1.0.0",
				"database":     "mongodb",
				"db_connected": false,
			})
			return
		}

		ctx, cancel := context.WithTimeout(c.Request.Context(), 2*time.Second)
		defer cancel()
		if err := database.PingMongoDB(ctx, db); err != nil {
			c.JSON(http.StatusServiceUnavailable, gin.H{
				"status":       "unhealthy",
				"app":          "PERFORMX REST API (MongoDB)",
				"version":      "1.0.0",
				"database":     "mongodb",
				"db_connected": false,
				"error":        err.Error(),
			})
			return
		}

		c.JSON(http.StatusOK, gin.H{
			"status":       "healthy",
			"app":          "PERFORMX REST API (MongoDB)",
			"version":      "1.0.0",
			"database":     "mongodb",
			"db_name":      db.Name(),
			"db_connected": true,
		})
	})

	var userRepo = mongodb.NewUserRepository(db)
	var goalRepo = mongodb.NewGoalRepository(db)
	var focusRepo = mongodb.NewFocusRepository(db)
	var trackRepo = mongodb.NewTrackRepository(db)

	authHandler := handlers.NewAuthHandler(cfg, userRepo)
	goalsHandler := handlers.NewGoalsHandler(goalRepo)
	focusHandler := handlers.NewFocusHandler(focusRepo)
	analyticsHandler := handlers.NewAnalyticsHandler(goalRepo, focusRepo, trackRepo)
	trackHandler := handlers.NewTrackHandler(trackRepo)
	aiAgentHandler := handlers.NewAIAgentHandler(cfg, goalRepo, focusRepo, trackRepo)

	// Public Routes
	api := r.Group("/api/v1")
	{
		auth := api.Group("/auth")
		{
			auth.POST("/signup", authHandler.Signup)
			auth.POST("/login", authHandler.Login)
			auth.POST("/google", authHandler.GoogleAuth)
		}

		// Protected Routes
		protected := api.Group("")
		protected.Use(middleware.AuthMiddleware(cfg))
		{
			// Goals
			protected.GET("/goals", goalsHandler.GetGoals)
			protected.POST("/goals", goalsHandler.CreateGoal)
			protected.PATCH("/goals/:id/increment", goalsHandler.IncrementProgress)
			protected.DELETE("/goals/:id", goalsHandler.DeleteGoal)

			// Focus Sessions
			protected.GET("/focus", focusHandler.GetSessions)
			protected.POST("/focus", focusHandler.LogSession)

			// Track Module (Comprehensive Attendance & Habits)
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

			// RAG AI Performance & Growth Agent
			ai := protected.Group("/ai")
			{
				ai.POST("/agent", aiAgentHandler.QueryAgent)
				ai.GET("/context", aiAgentHandler.GetRAGContext)
			}

			// Analytics & Performance Score
			protected.GET("/analytics/summary", analyticsHandler.GetAnalyticsSummary)
		}
	}

	return r
}

func isOriginAllowed(origin string, allowedOrigins map[string]struct{}) bool {
	if _, exact := allowedOrigins[origin]; exact {
		return true
	}
	for pattern := range allowedOrigins {
		prefix, hasWildcardPort := strings.CutSuffix(pattern, ":*")
		if !hasWildcardPort {
			continue
		}
		if !strings.HasPrefix(origin, prefix+":") {
			continue
		}
		portPart := origin[len(prefix)+1:]
		if portPart != "" && isDigitsOnly(portPart) {
			return true
		}
	}
	return false
}

func isDigitsOnly(s string) bool {
	for i := 0; i < len(s); i++ {
		if s[i] < '0' || s[i] > '9' {
			return false
		}
	}
	return len(s) > 0
}

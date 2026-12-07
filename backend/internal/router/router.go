package router

import (
	"net/http"

	"performax/backend/internal/config"
	"performax/backend/internal/handlers"
	"performax/backend/internal/middleware"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

func SetupRouter(cfg *config.Config, db *gorm.DB) *gin.Engine {
	r := gin.Default()

	allowedOrigins := make(map[string]struct{}, len(cfg.CORSAllowedOrigins))
	for _, origin := range cfg.CORSAllowedOrigins {
		allowedOrigins[origin] = struct{}{}
	}

	// CORS Middleware: allow requests without Origin (native mobile/CLI),
	// and strictly allowlist browser Origin headers when present.
	r.Use(func(c *gin.Context) {
		origin := c.GetHeader("Origin")
		if origin != "" {
			c.Writer.Header().Add("Vary", "Origin")
			if _, allowed := allowedOrigins[origin]; allowed {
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

	// Health Check
	r.GET("/health", func(c *gin.Context) {
		c.JSON(http.StatusOK, gin.H{
			"status":  "healthy",
			"app":     "PERFORMX REST API",
			"version": "1.0.0",
		})
	})

	// Handlers
	authHandler := handlers.NewAuthHandler(cfg, db)
	goalsHandler := handlers.NewGoalsHandler(db)
	focusHandler := handlers.NewFocusHandler(db)
	attendanceHandler := handlers.NewAttendanceHandler(db)
	analyticsHandler := handlers.NewAnalyticsHandler(db)
	trackHandler := handlers.NewTrackHandler(db)
	aiAgentHandler := handlers.NewAIAgentHandler(cfg, db)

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

			// Attendance (legacy)
			protected.GET("/attendance/categories", attendanceHandler.GetCategories)
			protected.POST("/attendance/categories", attendanceHandler.CreateCategory)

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

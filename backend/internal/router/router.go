package router

import (
	"performax/backend/internal/config"
	"performax/backend/internal/handlers"
	"performax/backend/internal/middleware"

	"github.com/gin-gonic/gin"
)

func SetupRouter(cfg *config.Config) *gin.Engine {
	r := gin.Default()

	// CORS Middleware
	r.Use(func(c *gin.Context) {
		c.Writer.Header().Set("Access-Control-Allow-Origin", "*")
		c.Writer.Header().Set("Access-Control-Allow-Credentials", "true")
		c.Writer.Header().Set("Access-Control-Allow-Headers", "Content-Type, Content-Length, Accept-Encoding, X-CSRF-Token, Authorization, accept, origin, Cache-Control, X-Requested-With")
		c.Writer.Header().Set("Access-Control-Allow-Methods", "POST, OPTIONS, GET, PUT, PATCH, DELETE")

		if c.Request.Method == "OPTIONS" {
			c.AbortWithStatus(204)
			return
		}
		c.Next()
	})

	// Health Check
	r.GET("/health", func(c *gin.Context) {
		c.JSON(200, gin.H{
			"status":  "healthy",
			"app":     "PERFORMX REST API",
			"version": "1.0.0",
		})
	})

	// Handlers
	authHandler := handlers.NewAuthHandler(cfg)
	goalsHandler := handlers.NewGoalsHandler()
	focusHandler := handlers.NewFocusHandler()
	attendanceHandler := handlers.NewAttendanceHandler()
	analyticsHandler := handlers.NewAnalyticsHandler()
	trackHandler := handlers.NewTrackHandler()

	// Public Routes
	api := r.Group("/api/v1")
	{
		auth := api.Group("/auth")
		{
			auth.POST("/signup", authHandler.Signup)
			auth.POST("/login", authHandler.Login)
		}

		// Protected Routes
		protected := api.Group("")
		protected.Use(middleware.AuthMiddleware(cfg))
		{
			// Goals
			protected.GET("/goals", goalsHandler.GetGoals)
			protected.POST("/goals", goalsHandler.CreateGoal)
			protected.PATCH("/goals/:id/increment", goalsHandler.IncrementProgress)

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
				track.GET("/today", trackHandler.GetTodayActivities)
				track.POST("/log", trackHandler.LogActivityEntry)
				track.POST("/checkin", trackHandler.CheckInCheckOut)
				track.GET("/summary", trackHandler.GetTrackSummary)
				track.GET("/history", trackHandler.GetTrackerHistory)
			}

			// Analytics & Performance Score
			protected.GET("/analytics/summary", analyticsHandler.GetAnalyticsSummary)
		}
	}

	return r
}

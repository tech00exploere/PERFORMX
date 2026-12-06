package handlers

import (
	"net/http"

	"performax/backend/internal/models"

	"github.com/gin-gonic/gin"
)

type AnalyticsHandler struct{}

func NewAnalyticsHandler() *AnalyticsHandler {
	return &AnalyticsHandler{}
}

func (h *AnalyticsHandler) GetAnalyticsSummary(c *gin.Context) {
	report := models.AnalyticsReport{
		Summary: models.DailyPerformanceSummary{
			Score:                82,
			StatusText:           "Great progress!",
			CompletedTargets:     7,
			TotalTargets:         9,
			FocusMinutesToday:    155, // 2h 35m
			AttendancePercentage: 92.0,
			CurrentStreakDays:    8,
		},
		WeeklyTrends: []models.WeeklyTrendPoint{
			{Day: "Mon", Score: 72},
			{Day: "Tue", Score: 85},
			{Day: "Wed", Score: 68},
			{Day: "Thu", Score: 90},
			{Day: "Fri", Score: 82},
			{Day: "Sat", Score: 95},
			{Day: "Sun", Score: 88},
		},
		TotalFocusHours:    18.5,
		GoalCompletionRate: 78.0,
	}

	c.JSON(http.StatusOK, report)
}

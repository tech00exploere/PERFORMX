package handlers

import (
	"math"
	"net/http"
	"time"

	"performax/backend/internal/middleware"
	"performax/backend/internal/models"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

type AnalyticsHandler struct {
	db *gorm.DB
}

func NewAnalyticsHandler(db *gorm.DB) *AnalyticsHandler {
	return &AnalyticsHandler{db: db}
}

func (h *AnalyticsHandler) GetAnalyticsSummary(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.db == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	reqLoc, locErr := resolveRequestLocation(c)
	if locErr != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": locErr.Error()})
		return
	}

	var goals []models.Goal
	if err := h.db.Where("user_id = ?", userID).Find(&goals).Error; err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to load goals"})
		return
	}

	completedGoals := 0
	for _, g := range goals {
		if g.IsCompleted {
			completedGoals++
		}
	}
	goalCompletionRate := 0.0
	if len(goals) > 0 {
		goalCompletionRate = (float64(completedGoals) / float64(len(goals))) * 100.0
	}

	nowLocal := time.Now().In(reqLoc)
	todayStart := time.Date(nowLocal.Year(), nowLocal.Month(), nowLocal.Day(), 0, 0, 0, 0, reqLoc)
	weekStartDate := todayStart.AddDate(0, 0, -6)
	todayStr := todayStart.Format("2006-01-02")
	weekStartStr := weekStartDate.Format("2006-01-02")

	var sessions []models.FocusSession
	if err := h.db.Where("user_id = ?", userID).Find(&sessions).Error; err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to load focus sessions"})
		return
	}

	totalFocusMinutes := 0
	focusMinutesToday := 0
	focusMinutesByDay := make(map[string]int)
	for _, s := range sessions {
		totalFocusMinutes += s.DurationMinutes
		sessionLocal := s.CompletedAt.In(reqLoc)
		dayKey := sessionLocal.Format("2006-01-02")
		focusMinutesByDay[dayKey] += s.DurationMinutes
		if !sessionLocal.Before(todayStart) {
			focusMinutesToday += s.DurationMinutes
		}
	}

	var weekOccurrences []models.DailyOccurrence
	if err := h.db.Joins("JOIN trackers ON trackers.id = daily_occurrences.tracker_id").
		Where("trackers.user_id = ? AND trackers.is_archived = false AND daily_occurrences.occurrence_date >= ? AND daily_occurrences.occurrence_date <= ?",
			userID, weekStartStr, todayStr).
		Find(&weekOccurrences).Error; err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to load weekly occurrences"})
		return
	}

	type dayStats struct {
		total     int
		completed int
	}
	occStatsByDay := make(map[string]dayStats)
	for _, occ := range weekOccurrences {
		st := occStatsByDay[occ.OccurrenceDate]
		st.total++
		if occ.Status != models.StatusPending && occ.Status != models.StatusAbsent {
			st.completed++
		}
		occStatsByDay[occ.OccurrenceDate] = st
	}

	todayStats := occStatsByDay[todayStr]
	attendancePct := 0.0
	if todayStats.total > 0 {
		attendancePct = (float64(todayStats.completed) / float64(todayStats.total)) * 100.0
	}

	streak, streakErr := computeConsistencyStreakForUser(h.db, userID, nowLocal)
	if streakErr != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to compute streak"})
		return
	}

	weeklyTrends := make([]models.WeeklyTrendPoint, 0, 7)
	for offset := -6; offset <= 0; offset++ {
		dayTime := todayStart.AddDate(0, 0, offset)
		dayKey := dayTime.Format("2006-01-02")
		dayLabel := dayTime.Format("Mon")

		occSt := occStatsByDay[dayKey]
		focusMins := focusMinutesByDay[dayKey]
		focusHours := math.Round((float64(focusMins)/60.0)*100) / 100

		dayScore := 0
		if occSt.total > 0 || focusMins > 0 {
			occScore := 0.0
			if occSt.total > 0 {
				occScore = (float64(occSt.completed) / float64(occSt.total)) * 70.0
			}
			// 120 minutes (2h) of focus contributes full 30 points
			focusScore := math.Min(float64(focusMins)/120.0, 1.0) * 30.0
			if occSt.total == 0 {
				focusScore = math.Min(float64(focusMins)/120.0, 1.0) * 100.0
			}
			dayScore = int(math.Round(occScore + focusScore))
			if dayScore > 100 {
				dayScore = 100
			}
		}

		weeklyTrends = append(weeklyTrends, models.WeeklyTrendPoint{
			Day:        dayLabel,
			Date:       dayKey,
			Score:      dayScore,
			FocusHours: focusHours,
		})
	}

	totalTargets := len(goals) + todayStats.total
	completedTargets := completedGoals + todayStats.completed
	score := 0
	if totalTargets > 0 || focusMinutesToday > 0 {
		if totalTargets > 0 {
			targetPart := (float64(completedTargets) / float64(totalTargets)) * 70.0
			focusPart := math.Min(float64(focusMinutesToday)/120.0, 1.0) * 30.0
			score = int(math.Round(targetPart + focusPart))
		} else {
			score = int(math.Round(math.Min(float64(focusMinutesToday)/120.0, 1.0) * 100.0))
		}
		if score > 100 {
			score = 100
		}
	}

	statusText := "Getting started"
	switch {
	case score >= 80:
		statusText = "Great progress!"
	case score >= 50:
		statusText = "On track"
	case totalTargets > 0 || focusMinutesToday > 0:
		statusText = "Needs push"
	}

	report := models.AnalyticsReport{
		Summary: models.DailyPerformanceSummary{
			Score:                score,
			StatusText:           statusText,
			CompletedTargets:     completedTargets,
			TotalTargets:         totalTargets,
			FocusMinutesToday:    focusMinutesToday,
			AttendancePercentage: attendancePct,
			CurrentStreakDays:    streak,
		},
		WeeklyTrends:       weeklyTrends,
		TotalFocusHours:    math.Round((float64(totalFocusMinutes)/60.0)*100) / 100,
		GoalCompletionRate: goalCompletionRate,
	}

	c.JSON(http.StatusOK, report)
}

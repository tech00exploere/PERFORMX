package handlers

import (
	"math"
	"net/http"
	"time"

	"performax/backend/internal/middleware"
	"performax/backend/internal/models"
	"performax/backend/internal/repositories"

	"github.com/gin-gonic/gin"
)

type AnalyticsHandler struct {
	goalRepo  repositories.GoalRepository
	focusRepo repositories.FocusRepository
	trackRepo repositories.TrackRepository
}

func NewAnalyticsHandler(goalRepo repositories.GoalRepository, focusRepo repositories.FocusRepository, trackRepo repositories.TrackRepository) *AnalyticsHandler {
	return &AnalyticsHandler{
		goalRepo:  goalRepo,
		focusRepo: focusRepo,
		trackRepo: trackRepo,
	}
}

func (h *AnalyticsHandler) GetAnalyticsSummary(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.goalRepo == nil || h.focusRepo == nil || h.trackRepo == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	reqLoc, locErr := resolveRequestLocation(c)
	if locErr != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": locErr.Error()})
		return
	}

	goals, err := h.goalRepo.FindGoalsByUserID(c.Request.Context(), userID)
	if err != nil {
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
	todayStr := todayStart.Format("2006-01-02")

	sessions, err := h.focusRepo.FindSessionsByUserID(c.Request.Context(), userID)
	if err != nil {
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

	weekOccurrences, err := h.trackRepo.FindOccurrencesByDate(c.Request.Context(), userID, todayStr)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to load occurrences"})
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

	streak, streakErr := h.trackRepo.ComputeConsistencyStreak(c.Request.Context(), userID, nowLocal)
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

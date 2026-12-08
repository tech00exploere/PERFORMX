package handlers

import (
	"context"
	"fmt"
	"math"
	"net/http"
	"strconv"
	"strings"
	"time"

	"performax/backend/internal/config"
	"performax/backend/internal/middleware"
	"performax/backend/internal/models"
	"performax/backend/internal/services"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

type AIAgentHandler struct {
	cfg           *config.Config
	db            *gorm.DB
	geminiService services.GeminiService
}

func NewAIAgentHandler(cfg *config.Config, db *gorm.DB) *AIAgentHandler {
	var gService services.GeminiService
	if cfg != nil {
		gService = services.NewGeminiService(cfg.GeminiAPIKey, cfg.GeminiModel, cfg.GeminiTimeoutSecs)
	}
	return &AIAgentHandler{cfg: cfg, db: db, geminiService: gService}
}

func NewAIAgentHandlerWithService(cfg *config.Config, db *gorm.DB, gService services.GeminiService) *AIAgentHandler {
	return &AIAgentHandler{cfg: cfg, db: db, geminiService: gService}
}

// QueryAgent processes user questions with RAG context retrieval & Gemini LLM completion
func (h *AIAgentHandler) QueryAgent(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.db == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	var req models.AIAgentQueryRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	query := strings.TrimSpace(req.Query)
	if query == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Query cannot be blank"})
		return
	}

	reqLoc, locErr := h.resolveLocation(c, req.UserTimezone)
	if locErr != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": locErr.Error()})
		return
	}

	// 1. Retrieve RAG User Context from PostgreSQL
	ragCtx, sources, err := h.retrieveRAGContext(c.Request.Context(), userID, reqLoc)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to retrieve RAG user context"})
		return
	}

	// 2. Synthesize or Generate AI Coach Response via Gemini LLM
	var reply string
	var suggestions []string
	isFallback := true
	provider := "fallback"
	notice := "Using basic coaching suggestions. Live AI generation is temporarily unavailable."

	if h.geminiService != nil {
		res, gemErr := h.geminiService.GenerateRAGCompletion(c.Request.Context(), query, ragCtx)
		if gemErr == nil && res != nil && strings.TrimSpace(res.Text) != "" {
			reply = res.Text
			isFallback = false
			provider = res.Model
			notice = res.Notice
			suggestions = []string{"How to boost my streak?", "Analyze my focus hours", "What goals should I prioritize?"}
		}
	}

	if isFallback {
		reply, suggestions = h.synthesizeRAGResponse(query, ragCtx, sources)
	}

	response := models.AIAgentQueryResponse{
		Query:          query,
		Reply:          reply,
		Suggestions:    suggestions,
		ContextSources: sources,
		ContextSummary: ragCtx,
		IsFallback:     isFallback,
		Provider:       provider,
		Notice:         notice,
		Timestamp:      time.Now().UTC(),
	}

	c.JSON(http.StatusOK, response)
}

// GetRAGContext returns user's active RAG context summary
func (h *AIAgentHandler) GetRAGContext(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.db == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	reqLoc, locErr := h.resolveLocation(c, "")
	if locErr != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": locErr.Error()})
		return
	}

	ragCtx, sources, err := h.retrieveRAGContext(c.Request.Context(), userID, reqLoc)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to retrieve RAG user context"})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"context": ragCtx,
		"sources": sources,
	})
}

func (h *AIAgentHandler) resolveLocation(c *gin.Context, timezoneReq string) (*time.Location, error) {
	tz := strings.TrimSpace(timezoneReq)
	if tz == "" {
		tz = strings.TrimSpace(c.Query("tz"))
	}
	if tz != "" {
		loc, err := time.LoadLocation(tz)
		if err == nil {
			return loc, nil
		}
	}

	if offsetStr := strings.TrimSpace(c.Query("tz_offset_minutes")); offsetStr != "" {
		offsetMins, err := strconv.Atoi(offsetStr)
		if err == nil && offsetMins >= -720 && offsetMins <= 840 {
			return time.FixedZone("UserZone", offsetMins*60), nil
		}
	}

	return time.UTC, nil
}

func (h *AIAgentHandler) retrieveRAGContext(ctx context.Context, userID uint, loc *time.Location) (models.RAGUserContext, []string, error) {
	nowLocal := time.Now().In(loc)
	todayStr := nowLocal.Format("2006-01-02")

	rag := models.RAGUserContext{
		UserID: userID,
		Date:   todayStr,
	}
	sources := make([]string, 0)

	// Query Goals
	var goals []models.Goal
	if err := h.db.WithContext(ctx).Where("user_id = ?", userID).Find(&goals).Error; err != nil {
		return rag, nil, err
	}
	if len(goals) > 0 {
		sources = append(sources, "Active Goals")
		for _, g := range goals {
			if g.IsCompleted {
				rag.CompletedGoalsCount++
			} else {
				rag.ActiveGoalsCount++
			}
		}
	}

	// Query Focus Sessions
	var sessions []models.FocusSession
	if err := h.db.WithContext(ctx).Where("user_id = ?", userID).Find(&sessions).Error; err != nil {
		return rag, nil, err
	}
	if len(sessions) > 0 {
		sources = append(sources, "Focus Analytics")
		totalMins := 0
		for _, s := range sessions {
			totalMins += s.DurationMinutes
			if s.CompletedAt.In(loc).Format("2006-01-02") == todayStr {
				rag.FocusMinutesToday += s.DurationMinutes
			}
		}
		rag.TotalFocusHours = math.Round((float64(totalMins)/60.0)*10) / 10
	}

	// Query Trackers & Daily Occurrences (Attendance vs Habit split)
	var trackers []models.Tracker
	if err := h.db.WithContext(ctx).Where("user_id = ? AND is_archived = false", userID).Find(&trackers).Error; err != nil {
		return rag, nil, err
	}
	trackerByID := make(map[uint]models.Tracker, len(trackers))
	for _, t := range trackers {
		trackerByID[t.ID] = t
	}

	var occurrences []models.DailyOccurrence
	if err := h.db.WithContext(ctx).Joins("JOIN trackers ON trackers.id = daily_occurrences.tracker_id").
		Where("trackers.user_id = ? AND trackers.is_archived = false AND daily_occurrences.occurrence_date = ?", userID, todayStr).
		Preload("Entries").
		Find(&occurrences).Error; err != nil {
		return rag, nil, err
	}

	if len(occurrences) > 0 || len(trackers) > 0 {
		sources = append(sources, "Track Consistency")
		attPresent := 0
		attTotal := 0

		for _, occ := range occurrences {
			if occ.Status == models.StatusPending {
				rag.PendingActivities++
			} else if occ.Status == models.StatusPresent || occ.Status == models.StatusLate {
				rag.CompletedActivities++
			}

			tracker, known := trackerByID[occ.TrackerID]
			if known && tracker.Type == models.TrackerTypeAttendance {
				switch occ.Status {
				case models.StatusPresent, models.StatusLate:
					attPresent++
					attTotal++
				case models.StatusAbsent:
					attTotal++
				}
			}
		}

		if attTotal > 0 {
			rag.AttendancePercentage = math.Round((float64(attPresent)/float64(attTotal))*1000) / 10
		} else {
			rag.AttendancePercentage = 0.0
		}

		streak, streakErr := h.computeStreak(ctx, userID, nowLocal)
		if streakErr == nil {
			rag.ConsistencyStreak = streak
		}
	}

	// Query Reflection Entry
	var lastEntry models.ActivityEntry
	err := h.db.WithContext(ctx).Where("user_id = ? AND notes != ''", userID).
		Order("created_at desc").First(&lastEntry).Error
	if err == nil && lastEntry.Notes != "" {
		sources = append(sources, "Daily Reflections")
		rag.LastReviewReflection = lastEntry.Notes
	}

	return rag, sources, nil
}

func (h *AIAgentHandler) computeStreak(ctx context.Context, userID uint, nowLocal time.Time) (int, error) {
	todayStr := nowLocal.Format("2006-01-02")
	windowStart := nowLocal.AddDate(0, 0, -60).Format("2006-01-02")

	var rows []models.DailyOccurrence
	if err := h.db.WithContext(ctx).Joins("JOIN trackers ON trackers.id = daily_occurrences.tracker_id").
		Where("trackers.user_id = ? AND trackers.is_archived = false AND daily_occurrences.occurrence_date >= ? AND daily_occurrences.occurrence_date <= ?",
			userID, windowStart, todayStr).
		Find(&rows).Error; err != nil {
		return 0, err
	}

	byDate := make(map[string]bool)
	for _, r := range rows {
		if r.Status == models.StatusPresent || r.Status == models.StatusLate {
			byDate[r.OccurrenceDate] = true
		}
	}

	streak := 0
	for offset := 0; offset < 60; offset++ {
		dayStr := nowLocal.AddDate(0, 0, -offset).Format("2006-01-02")
		if !byDate[dayStr] {
			if offset == 0 {
				continue // Today is not finished yet
			}
			break
		}
		streak++
	}

	return streak, nil
}

func (h *AIAgentHandler) synthesizeRAGResponse(query string, ctx models.RAGUserContext, sources []string) (string, []string) {
	q := strings.ToLower(query)

	if strings.Contains(q, "streak") || strings.Contains(q, "consistency") {
		if ctx.ConsistencyStreak > 0 {
			reply := fmt.Sprintf("🔥 **Consistency Insight**:\nYou have an active **%d-day streak** with **%.1f%% attendance**.\n\n📌 **Recommended Next Steps**:\n- Complete your %d pending scheduled activity.\n- Maintain your daily focus session to protect your streak.",
				ctx.ConsistencyStreak, ctx.AttendancePercentage, ctx.PendingActivities)
			return reply, []string{"How to boost my focus hours?", "Analyze my active goals", "Show my track history"}
		}
		reply := "🔥 **Consistency Insight**:\nYou do not have an active streak yet. Complete your pending scheduled activities today to launch your consistency streak!"
		return reply, []string{"Create a new habit", "How to track attendance?", "Start a focus timer"}
	}

	if strings.Contains(q, "focus") || strings.Contains(q, "time") || strings.Contains(q, "hours") {
		if ctx.TotalFocusHours > 0 || ctx.FocusMinutesToday > 0 {
			reply := fmt.Sprintf("⏱️ **Focus Analysis**:\nYou have logged **%.1fh total focus time** (**%d mins today**).\n\n💡 **Optimization Tips**:\n- Use 50-minute Deep Work blocks for high-cognitive tasks.\n- Take 5-minute structured breaks to prevent burnout.",
				ctx.TotalFocusHours, ctx.FocusMinutesToday)
			return reply, []string{"Start a 25-min focus session", "How to increase my streak?", "Analyze my goals"}
		}
		reply := "⏱️ **Focus Analysis**:\nYou have zero recorded focus sessions. Start a Pomodoro timer in the Focus tab to build your productivity record!"
		return reply, []string{"Start a 25-min focus session", "What goals should I set?", "How to track activities?"}
	}

	if strings.Contains(q, "goal") || strings.Contains(q, "target") || strings.Contains(q, "priority") {
		if ctx.ActiveGoalsCount > 0 || ctx.CompletedGoalsCount > 0 {
			reply := fmt.Sprintf("🎯 **Goal Execution Roadmap**:\nYou have **%d active goals** and **%d completed goals**.\n\n📌 **Recommended Actions**:\n- Break large monthly goals into daily units.\n- Align your focus timer tags directly with your active goals.",
				ctx.ActiveGoalsCount, ctx.CompletedGoalsCount)
			return reply, []string{"How to build better habits?", "Analyze my focus hours", "What should I do today?"}
		}
		reply := "🎯 **Goal Execution Roadmap**:\nYou currently have no active goals defined. Tap the Goals tab to create your first target!"
		return reply, []string{"Create my first goal", "How to track attendance?", "How to boost my streak?"}
	}

	// General RAG Growth Response
	if len(sources) > 0 {
		reflectionNote := ""
		if ctx.LastReviewReflection != "" {
			reflectionNote = fmt.Sprintf("\n\n📝 **Recent Reflection**: \"%s\"", ctx.LastReviewReflection)
		}

		reply := fmt.Sprintf("🚀 **PERFORMX Personal Growth Plan**:\nBased on your active records (%d active goals, %.1fh focus time, %d-day streak):%s\n\n1. **Priority**: Complete your %d pending activity for today.\n2. **Deep Work**: Block 45 minutes for your top goal.\n3. **Reflection**: Complete your daily review before sleeping.",
			ctx.ActiveGoalsCount, ctx.TotalFocusHours, ctx.ConsistencyStreak, reflectionNote, ctx.PendingActivities)
		return reply, []string{"How to boost my streak?", "Analyze my focus hours", "How to reach my goals faster?"}
	}

	reply := "🚀 **PERFORMX Personal Growth Coach**:\nI am your AI agent for daily productivity, performance analytics, and personal growth.\n\nTo get started, set your first Goal or Activity Tracker, and I will generate customized RAG growth recommendations based on your real performance!"
	return reply, []string{"Create my first goal", "Create an activity tracker", "Start a focus timer"}
}

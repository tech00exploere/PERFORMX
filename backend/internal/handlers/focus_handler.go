package handlers

import (
	"net/http"
	"strings"
	"time"

	"performax/backend/internal/middleware"
	"performax/backend/internal/models"
	"performax/backend/internal/repositories"

	"github.com/gin-gonic/gin"
)

type FocusHandler struct {
	focusRepo repositories.FocusRepository
}

func NewFocusHandler(focusRepo repositories.FocusRepository) *FocusHandler {
	return &FocusHandler{focusRepo: focusRepo}
}

func (h *FocusHandler) GetSessions(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.focusRepo == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	sessions, err := h.focusRepo.FindSessionsByUserID(c.Request.Context(), userID)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to fetch focus sessions"})
		return
	}

	c.JSON(http.StatusOK, gin.H{"focus_sessions": sessions})
}

func (h *FocusHandler) LogSession(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.focusRepo == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	var req models.CreateFocusSessionRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	tagOrGoal := strings.TrimSpace(req.TagOrGoal)
	if tagOrGoal == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": "tag_or_goal cannot be blank"})
		return
	}

	sessionType := strings.TrimSpace(req.Type)
	if sessionType == "" {
		sessionType = "Pomodoro"
	}
	switch sessionType {
	case "Pomodoro", "Deep Work", "Custom":
	default:
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid session type: must be Pomodoro, Deep Work, or Custom"})
		return
	}

	session := models.FocusSession{
		UserID:          userID,
		TagOrGoal:       tagOrGoal,
		DurationMinutes: req.DurationMinutes,
		Type:            sessionType,
		CompletedAt:     time.Now().UTC(),
	}

	if err := h.focusRepo.CreateSession(c.Request.Context(), &session); err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to record focus session"})
		return
	}

	c.JSON(http.StatusCreated, session)
}

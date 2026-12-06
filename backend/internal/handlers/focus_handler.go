package handlers

import (
	"net/http"
	"strings"
	"time"

	"performax/backend/internal/middleware"
	"performax/backend/internal/models"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

type FocusHandler struct {
	db *gorm.DB
}

func NewFocusHandler(db *gorm.DB) *FocusHandler {
	return &FocusHandler{db: db}
}

func (h *FocusHandler) GetSessions(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.db == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	sessions := make([]models.FocusSession, 0)
	if err := h.db.Where("user_id = ?", userID).Order("completed_at desc").Find(&sessions).Error; err != nil {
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
	if h.db == nil {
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

	if err := h.db.Create(&session).Error; err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to record focus session"})
		return
	}

	c.JSON(http.StatusCreated, session)
}

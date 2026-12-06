package handlers

import (
	"net/http"
	"time"

	"performax/backend/internal/database"
	"performax/backend/internal/models"

	"github.com/gin-gonic/gin"
)

type FocusHandler struct{}

func NewFocusHandler() *FocusHandler {
	return &FocusHandler{}
}

func (h *FocusHandler) GetSessions(c *gin.Context) {
	userID := c.MustGet("user_id").(uint)

	var sessions []models.FocusSession
	if database.DB != nil {
		database.DB.Where("user_id = ?", userID).Order("completed_at desc").Find(&sessions)
	} else {
		sessions = []models.FocusSession{
			{
				ID:              1,
				UserID:          userID,
				TagOrGoal:       "Learning Flutter",
				DurationMinutes: 45,
				Type:            "Pomodoro",
				CompletedAt:     time.Now().Add(-4 * time.Hour),
			},
			{
				ID:              2,
				UserID:          userID,
				TagOrGoal:       "DSA Array & Strings",
				DurationMinutes: 60,
				Type:            "Deep Work",
				CompletedAt:     time.Now().Add(-2 * time.Hour),
			},
		}
	}

	c.JSON(http.StatusOK, gin.H{"focus_sessions": sessions})
}

func (h *FocusHandler) LogSession(c *gin.Context) {
	userID := c.MustGet("user_id").(uint)

	var req models.CreateFocusSessionRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	sessionType := req.Type
	if sessionType == "" {
		sessionType = "Pomodoro"
	}

	session := models.FocusSession{
		UserID:          userID,
		TagOrGoal:       req.TagOrGoal,
		DurationMinutes: req.DurationMinutes,
		Type:            sessionType,
		CompletedAt:     time.Now(),
	}

	if database.DB != nil {
		if err := database.DB.Create(&session).Error; err != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to record focus session"})
			return
		}
	} else {
		session.ID = uint(time.Now().Unix())
	}

	c.JSON(http.StatusCreated, session)
}

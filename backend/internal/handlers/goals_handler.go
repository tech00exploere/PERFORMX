package handlers

import (
	"errors"
	"io"
	"net/http"
	"strconv"
	"strings"

	"performax/backend/internal/middleware"
	"performax/backend/internal/models"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

type GoalsHandler struct {
	db *gorm.DB
}

func NewGoalsHandler(db *gorm.DB) *GoalsHandler {
	return &GoalsHandler{db: db}
}

func (h *GoalsHandler) GetGoals(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.db == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	goals := make([]models.Goal, 0)
	if err := h.db.Where("user_id = ?", userID).Find(&goals).Error; err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to fetch goals"})
		return
	}

	c.JSON(http.StatusOK, gin.H{"goals": goals})
}

func (h *GoalsHandler) CreateGoal(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.db == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	var req models.CreateGoalRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	title := strings.TrimSpace(req.Title)
	if title == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Title cannot be blank"})
		return
	}

	category := strings.TrimSpace(req.Category)
	if category == "" {
		category = "General"
	}

	unitLabel := strings.TrimSpace(req.UnitLabel)
	if unitLabel == "" {
		unitLabel = "tasks"
	}

	timeframe := strings.ToLower(strings.TrimSpace(req.Timeframe))
	if timeframe == "" {
		timeframe = "monthly"
	}
	switch timeframe {
	case "daily", "weekly", "monthly", "yearly":
	default:
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid timeframe: must be daily, weekly, monthly, or yearly"})
		return
	}

	goal := models.Goal{
		UserID:         userID,
		Title:          title,
		Category:       category,
		CompletedUnits: 0,
		TotalUnits:     req.TotalUnits,
		UnitLabel:      unitLabel,
		Deadline:       req.Deadline,
		Timeframe:      timeframe,
	}

	if err := h.db.Create(&goal).Error; err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to create goal"})
		return
	}

	c.JSON(http.StatusCreated, goal)
}

func (h *GoalsHandler) IncrementProgress(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.db == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	goalID, err := strconv.ParseUint(c.Param("id"), 10, 64)
	if err != nil || goalID == 0 {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid goal ID"})
		return
	}

	incrementBy := 1
	var req models.UpdateGoalProgressRequest
	if bindErr := c.ShouldBindJSON(&req); bindErr != nil && !errors.Is(bindErr, io.EOF) {
		c.JSON(http.StatusBadRequest, gin.H{"error": bindErr.Error()})
		return
	}
	if req.IncrementBy < 0 {
		c.JSON(http.StatusBadRequest, gin.H{"error": "increment_by cannot be negative"})
		return
	}
	if req.IncrementBy > 0 {
		incrementBy = req.IncrementBy
	}

	var goal models.Goal
	if err := h.db.Where("id = ? AND user_id = ?", uint(goalID), userID).First(&goal).Error; err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			c.JSON(http.StatusNotFound, gin.H{"error": "Goal not found"})
			return
		}
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to load goal"})
		return
	}

	goal.CompletedUnits += incrementBy
	if goal.CompletedUnits >= goal.TotalUnits {
		goal.CompletedUnits = goal.TotalUnits
		goal.IsCompleted = true
	}

	if err := h.db.Save(&goal).Error; err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to update goal"})
		return
	}

	c.JSON(http.StatusOK, goal)
}

func (h *GoalsHandler) DeleteGoal(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.db == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	goalID, err := strconv.ParseUint(c.Param("id"), 10, 64)
	if err != nil || goalID == 0 {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid goal ID"})
		return
	}

	res := h.db.Where("id = ? AND user_id = ?", uint(goalID), userID).Delete(&models.Goal{})
	if res.Error != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to delete goal"})
		return
	}
	if res.RowsAffected == 0 {
		c.JSON(http.StatusNotFound, gin.H{"error": "Goal not found"})
		return
	}

	c.JSON(http.StatusOK, gin.H{"message": "Goal deleted", "id": uint(goalID)})
}

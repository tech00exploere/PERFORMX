package handlers

import (
	"errors"
	"io"
	"net/http"
	"strings"

	"performax/backend/internal/middleware"
	"performax/backend/internal/models"
	"performax/backend/internal/repositories"

	"github.com/gin-gonic/gin"
	"go.mongodb.org/mongo-driver/v2/bson"
)

type GoalsHandler struct {
	goalRepo repositories.GoalRepository
}

func NewGoalsHandler(goalRepo repositories.GoalRepository) *GoalsHandler {
	return &GoalsHandler{goalRepo: goalRepo}
}

func (h *GoalsHandler) GetGoals(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.goalRepo == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	goals, err := h.goalRepo.FindGoalsByUserID(c.Request.Context(), userID)
	if err != nil {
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
	if h.goalRepo == nil {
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

	if err := h.goalRepo.CreateGoal(c.Request.Context(), &goal); err != nil {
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
	if h.goalRepo == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	goalID, err := bson.ObjectIDFromHex(c.Param("id"))
	if err != nil || goalID.IsZero() {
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

	goal, err := h.goalRepo.IncrementGoalProgress(c.Request.Context(), goalID, userID, incrementBy)
	if err != nil {
		if strings.Contains(err.Error(), "not found") {
			c.JSON(http.StatusNotFound, gin.H{"error": "Goal not found"})
			return
		}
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
	if h.goalRepo == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	goalID, err := bson.ObjectIDFromHex(c.Param("id"))
	if err != nil || goalID.IsZero() {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid goal ID"})
		return
	}

	if err := h.goalRepo.DeleteGoal(c.Request.Context(), goalID, userID); err != nil {
		if strings.Contains(err.Error(), "not found") {
			c.JSON(http.StatusNotFound, gin.H{"error": "Goal not found"})
			return
		}
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to delete goal"})
		return
	}

	c.JSON(http.StatusOK, gin.H{"message": "Goal deleted", "id": goalID.Hex()})
}

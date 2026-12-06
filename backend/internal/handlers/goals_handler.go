package handlers

import (
	"net/http"
	"time"

	"performax/backend/internal/database"
	"performax/backend/internal/models"

	"github.com/gin-gonic/gin"
)

type GoalsHandler struct{}

func NewGoalsHandler() *GoalsHandler {
	return &GoalsHandler{}
}

func (h *GoalsHandler) GetGoals(c *gin.Context) {
	userID := c.MustGet("user_id").(uint)

	var goals []models.Goal
	if database.DB != nil {
		database.DB.Where("user_id = ?", userID).Find(&goals)
	} else {
		// Mock Data response if DB is offline
		goals = []models.Goal{
			{
				ID:             1,
				UserID:         userID,
				Title:          "Complete 50 DSA problems",
				Category:       "Coding",
				CompletedUnits: 32,
				TotalUnits:     50,
				UnitLabel:      "problems",
				Deadline:       time.Now().AddDate(0, 0, 18),
				Timeframe:      "monthly",
			},
			{
				ID:             2,
				UserID:         userID,
				Title:          "Learn Flutter & Riverpod",
				Category:       "Skill",
				CompletedUnits: 8,
				TotalUnits:     20,
				UnitLabel:      "topics",
				Deadline:       time.Now().AddDate(0, 0, 10),
				Timeframe:      "monthly",
			},
		}
	}

	c.JSON(http.StatusOK, gin.H{"goals": goals})
}

func (h *GoalsHandler) CreateGoal(c *gin.Context) {
	userID := c.MustGet("user_id").(uint)

	var req models.CreateGoalRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	timeframe := req.Timeframe
	if timeframe == "" {
		timeframe = "monthly"
	}

	goal := models.Goal{
		UserID:         userID,
		Title:          req.Title,
		Category:       req.Category,
		CompletedUnits: 0,
		TotalUnits:     req.TotalUnits,
		UnitLabel:      req.UnitLabel,
		Deadline:       req.Deadline,
		Timeframe:      timeframe,
	}

	if database.DB != nil {
		if err := database.DB.Create(&goal).Error; err != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to create goal"})
			return
		}
	} else {
		goal.ID = uint(time.Now().Unix())
	}

	c.JSON(http.StatusCreated, goal)
}

func (h *GoalsHandler) IncrementProgress(c *gin.Context) {
	userID := c.MustGet("user_id").(uint)
	goalID := c.Param("id")

	var goal models.Goal
	if database.DB != nil {
		if err := database.DB.Where("id = ? AND user_id = ?", goalID, userID).First(&goal).Error; err != nil {
			c.JSON(http.StatusNotFound, gin.H{"error": "Goal not found"})
			return
		}

		goal.CompletedUnits += 1
		if goal.CompletedUnits >= goal.TotalUnits {
			goal.CompletedUnits = goal.TotalUnits
			goal.IsCompleted = true
		}

		database.DB.Save(&goal)
	} else {
		goal.ID = 1
		goal.CompletedUnits = 33
		goal.TotalUnits = 50
	}

	c.JSON(http.StatusOK, goal)
}

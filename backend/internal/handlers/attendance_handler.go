package handlers

import (
	"net/http"

	"performax/backend/internal/database"
	"performax/backend/internal/models"

	"github.com/gin-gonic/gin"
)

type AttendanceHandler struct{}

func NewAttendanceHandler() *AttendanceHandler {
	return &AttendanceHandler{}
}

func (h *AttendanceHandler) GetCategories(c *gin.Context) {
	userID := c.MustGet("user_id").(uint)

	var categories []models.AttendanceCategory
	if database.DB != nil {
		database.DB.Where("user_id = ?", userID).Preload("Logs").Find(&categories)
	} else {
		categories = []models.AttendanceCategory{
			{
				ID:                 1,
				UserID:             userID,
				Name:               "College / Work",
				AttendedDays:       23,
				TotalScheduledDays: 25,
				IconName:           "school",
			},
			{
				ID:                 2,
				UserID:             userID,
				Name:               "Gym & Fitness",
				AttendedDays:       16,
				TotalScheduledDays: 20,
				IconName:           "fitness",
			},
			{
				ID:                 3,
				UserID:             userID,
				Name:               "Daily Study Session",
				AttendedDays:       27,
				TotalScheduledDays: 30,
				IconName:           "book",
			},
		}
	}

	c.JSON(http.StatusOK, gin.H{"categories": categories})
}

func (h *AttendanceHandler) CreateCategory(c *gin.Context) {
	userID := c.MustGet("user_id").(uint)

	var req models.CreateCategoryRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	category := models.AttendanceCategory{
		UserID:             userID,
		Name:               req.Name,
		TotalScheduledDays: req.TotalScheduledDays,
		IconName:           req.IconName,
	}

	if database.DB != nil {
		if err := database.DB.Create(&category).Error; err != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to create attendance category"})
			return
		}
	} else {
		category.ID = 1
	}

	c.JSON(http.StatusCreated, category)
}

package handlers

import (
	"net/http"
	"strings"

	"performax/backend/internal/middleware"
	"performax/backend/internal/models"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

type AttendanceHandler struct {
	db *gorm.DB
}

func NewAttendanceHandler(db *gorm.DB) *AttendanceHandler {
	return &AttendanceHandler{db: db}
}

func (h *AttendanceHandler) GetCategories(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.db == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	categories := make([]models.AttendanceCategory, 0)
	if err := h.db.Where("user_id = ?", userID).Preload("Logs").Find(&categories).Error; err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to fetch attendance categories"})
		return
	}

	c.JSON(http.StatusOK, gin.H{"categories": categories})
}

func (h *AttendanceHandler) CreateCategory(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.db == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	var req models.CreateCategoryRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	name := strings.TrimSpace(req.Name)
	if name == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Category name cannot be blank"})
		return
	}

	if req.TotalScheduledDays < 0 {
		c.JSON(http.StatusBadRequest, gin.H{"error": "total_scheduled_days cannot be negative"})
		return
	}

	iconName := strings.TrimSpace(req.IconName)
	if iconName == "" {
		iconName = "check"
	}

	category := models.AttendanceCategory{
		UserID:             userID,
		Name:               name,
		TotalScheduledDays: req.TotalScheduledDays,
		IconName:           iconName,
	}

	if err := h.db.Create(&category).Error; err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to create attendance category"})
		return
	}

	c.JSON(http.StatusCreated, category)
}

package models

import (
	"time"

	"gorm.io/gorm"
)

type Goal struct {
	ID             uint           `gorm:"primaryKey" json:"id"`
	UserID         uint           `gorm:"not null;index" json:"user_id"`
	Title          string         `gorm:"type:varchar(200);not null" json:"title"`
	Category       string         `gorm:"type:varchar(50);not null;default:'General'" json:"category"`
	CompletedUnits int            `gorm:"default:0" json:"completed_units"`
	TotalUnits     int            `gorm:"not null" json:"total_units"`
	UnitLabel      string         `gorm:"type:varchar(50);not null;default:'tasks'" json:"unit_label"`
	Deadline       time.Time      `json:"deadline"`
	Timeframe      string         `gorm:"type:varchar(20);not null;default:'monthly'" json:"timeframe"` // daily, weekly, monthly, yearly
	IsCompleted    bool           `gorm:"default:false" json:"is_completed"`
	CreatedAt      time.Time      `json:"created_at"`
	UpdatedAt      time.Time      `json:"updated_at"`
	DeletedAt      gorm.DeletedAt `gorm:"index" json:"-"`
}

type CreateGoalRequest struct {
	Title      string    `json:"title" binding:"required"`
	Category   string    `json:"category"`
	TotalUnits int       `json:"total_units" binding:"required,gt=0"`
	UnitLabel  string    `json:"unit_label"`
	Deadline   time.Time `json:"deadline"`
	Timeframe  string    `json:"timeframe"`
}

type UpdateGoalProgressRequest struct {
	IncrementBy int `json:"increment_by"`
}

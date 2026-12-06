package models

import (
	"time"
)

type AttendanceCategory struct {
	ID                 uint      `gorm:"primaryKey" json:"id"`
	UserID             uint      `gorm:"not null;index" json:"user_id"`
	Name               string    `gorm:"type:varchar(100);not null" json:"name"`
	AttendedDays       int       `gorm:"default:0" json:"attended_days"`
	TotalScheduledDays int       `gorm:"default:0" json:"total_scheduled_days"`
	IconName           string    `gorm:"type:varchar(50);default:'check'" json:"icon_name"`
	CreatedAt          time.Time `json:"created_at"`
	UpdatedAt          time.Time `json:"updated_at"`

	Logs []AttendanceLog `gorm:"foreignKey:CategoryID" json:"logs,omitempty"`
}

type AttendanceLog struct {
	ID         uint      `gorm:"primaryKey" json:"id"`
	CategoryID uint      `gorm:"not null;index" json:"category_id"`
	Date       time.Time `gorm:"type:date;not null" json:"date"`
	Status     string    `gorm:"type:varchar(20);not null;default:'present'" json:"status"` // present, absent, excused
	CreatedAt  time.Time `json:"created_at"`
}

type CreateCategoryRequest struct {
	Name               string `json:"name" binding:"required"`
	TotalScheduledDays int    `json:"total_scheduled_days"`
	IconName           string `json:"icon_name"`
}

type LogAttendanceRequest struct {
	CategoryID uint   `json:"category_id" binding:"required"`
	Date       string `json:"date" binding:"required"` // YYYY-MM-DD
	Status     string `json:"status" binding:"required"`
}

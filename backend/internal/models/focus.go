package models

import (
	"time"
)

type FocusSession struct {
	ID              uint      `gorm:"primaryKey" json:"id"`
	UserID          uint      `gorm:"not null;index" json:"user_id"`
	TagOrGoal       string    `gorm:"type:varchar(100);not null" json:"tag_or_goal"`
	DurationMinutes int       `gorm:"not null" json:"duration_minutes"`
	Type            string    `gorm:"type:varchar(50);default:'Pomodoro'" json:"type"` // Pomodoro, Deep Work, Custom
	CompletedAt     time.Time `json:"completed_at"`
	CreatedAt       time.Time `json:"created_at"`
}

type CreateFocusSessionRequest struct {
	TagOrGoal       string `json:"tag_or_goal" binding:"required"`
	DurationMinutes int    `json:"duration_minutes" binding:"required,gt=0"`
	Type            string `json:"type"`
}

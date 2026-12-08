package models

import (
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"
)

type AttendanceCategory struct {
	ID                 bson.ObjectID   `bson:"_id,omitempty" json:"id"`
	UserID             bson.ObjectID   `bson:"user_id" json:"user_id"`
	Name               string          `bson:"name" json:"name"`
	AttendedDays       int             `bson:"attended_days" json:"attended_days"`
	TotalScheduledDays int             `bson:"total_scheduled_days" json:"total_scheduled_days"`
	IconName           string          `bson:"icon_name" json:"icon_name"`
	Logs               []AttendanceLog `bson:"logs,omitempty" json:"logs,omitempty"`
	CreatedAt          time.Time       `bson:"created_at" json:"created_at"`
	UpdatedAt          time.Time       `bson:"updated_at" json:"updated_at"`
}

type AttendanceLog struct {
	ID         bson.ObjectID `bson:"_id,omitempty" json:"id"`
	CategoryID bson.ObjectID `bson:"category_id" json:"category_id"`
	Date       time.Time     `bson:"date" json:"date"`
	Status     string        `bson:"status" json:"status"` // present, absent, excused
	CreatedAt  time.Time     `bson:"created_at" json:"created_at"`
}

type CreateCategoryRequest struct {
	Name               string `json:"name" binding:"required"`
	TotalScheduledDays int    `json:"total_scheduled_days"`
	IconName           string `json:"icon_name"`
}

type LogAttendanceRequest struct {
	CategoryID string `json:"category_id" binding:"required"`
	Date       string `json:"date" binding:"required"` // YYYY-MM-DD
	Status     string `json:"status" binding:"required"`
}

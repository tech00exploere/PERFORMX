package models

import (
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"
)

type Goal struct {
	ID             bson.ObjectID `bson:"_id,omitempty" json:"id"`
	UserID         bson.ObjectID `bson:"user_id" json:"user_id"`
	Title          string        `bson:"title" json:"title"`
	Category       string        `bson:"category" json:"category"`
	CompletedUnits int           `bson:"completed_units" json:"completed_units"`
	TotalUnits     int           `bson:"total_units" json:"total_units"`
	UnitLabel      string        `bson:"unit_label" json:"unit_label"`
	Deadline       time.Time     `bson:"deadline" json:"deadline"`
	Timeframe      string        `bson:"timeframe" json:"timeframe"` // daily, weekly, monthly, yearly
	IsCompleted    bool          `bson:"is_completed" json:"is_completed"`
	CreatedAt      time.Time     `bson:"created_at" json:"created_at"`
	UpdatedAt      time.Time     `bson:"updated_at" json:"updated_at"`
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

package models

import (
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"
)

type FocusSession struct {
	ID              bson.ObjectID `bson:"_id,omitempty" json:"id"`
	UserID          bson.ObjectID `bson:"user_id" json:"user_id"`
	TagOrGoal       string        `bson:"tag_or_goal" json:"tag_or_goal"`
	DurationMinutes int           `bson:"duration_minutes" json:"duration_minutes"`
	Type            string        `bson:"type" json:"type"` // Pomodoro, Deep Work, Custom
	CompletedAt     time.Time     `bson:"completed_at" json:"completed_at"`
	CreatedAt       time.Time     `bson:"created_at" json:"created_at"`
}

type CreateFocusSessionRequest struct {
	TagOrGoal       string `json:"tag_or_goal" binding:"required"`
	DurationMinutes int    `json:"duration_minutes" binding:"required,gt=0"`
	Type            string `json:"type"`
}

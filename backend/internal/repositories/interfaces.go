package repositories

import (
	"context"
	"time"

	"performax/backend/internal/models"

	"go.mongodb.org/mongo-driver/v2/bson"
)

type UserRepository interface {
	CreateUser(ctx context.Context, user *models.User) error
	FindByEmail(ctx context.Context, email string) (*models.User, error)
	FindByGoogleID(ctx context.Context, googleID string) (*models.User, error)
	FindByID(ctx context.Context, id bson.ObjectID) (*models.User, error)
	LinkGoogleID(ctx context.Context, userID bson.ObjectID, googleID string, avatarURL string) error
}

type GoalRepository interface {
	CreateGoal(ctx context.Context, goal *models.Goal) error
	FindGoalsByUserID(ctx context.Context, userID bson.ObjectID) ([]models.Goal, error)
	FindGoalByIDAndUserID(ctx context.Context, goalID, userID bson.ObjectID) (*models.Goal, error)
	IncrementGoalProgress(ctx context.Context, goalID, userID bson.ObjectID, increment int) (*models.Goal, error)
	DeleteGoal(ctx context.Context, goalID, userID bson.ObjectID) error
}

type FocusRepository interface {
	CreateSession(ctx context.Context, session *models.FocusSession) error
	FindSessionsByUserID(ctx context.Context, userID bson.ObjectID) ([]models.FocusSession, error)
}

type TrackRepository interface {
	CreateTracker(ctx context.Context, tracker *models.Tracker) error
	FindTrackersByUserID(ctx context.Context, userID bson.ObjectID) ([]models.Tracker, error)
	FindTrackerByIDAndUserID(ctx context.Context, trackerID, userID bson.ObjectID) (*models.Tracker, error)
	ArchiveTracker(ctx context.Context, trackerID, userID bson.ObjectID) error
	GetOrCreateOccurrence(ctx context.Context, userID, trackerID, scheduleID bson.ObjectID, dateStr string) (*models.DailyOccurrence, error)
	FindOccurrencesByDate(ctx context.Context, userID bson.ObjectID, dateStr string) ([]models.DailyOccurrence, error)
	FindOccurrencesByMonth(ctx context.Context, userID bson.ObjectID, monthStr string, trackerID *bson.ObjectID) ([]models.DailyOccurrence, error)
	LogActivity(ctx context.Context, userID, occurrenceID bson.ObjectID, status models.OccurrenceStatus, measuredVal float64, notes string) error
	CheckInCheckOut(ctx context.Context, userID, occurrenceID bson.ObjectID, action, notes string) (*models.ActivityEntry, error)
	FindLastUserReflection(ctx context.Context, userID bson.ObjectID) (string, error)
	ComputeConsistencyStreak(ctx context.Context, userID bson.ObjectID, nowLocal time.Time) (int, error)
}

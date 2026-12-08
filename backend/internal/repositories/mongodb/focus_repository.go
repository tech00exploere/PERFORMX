package mongodb

import (
	"context"
	"time"

	"performax/backend/internal/models"
	"performax/backend/internal/repositories"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
)

type focusRepository struct {
	collection *mongo.Collection
}

func NewFocusRepository(db *mongo.Database) repositories.FocusRepository {
	if db == nil {
		return nil
	}
	return &focusRepository{collection: db.Collection("focus_sessions")}
}

func (r *focusRepository) CreateSession(ctx context.Context, session *models.FocusSession) error {
	now := time.Now().UTC()
	session.CreatedAt = now
	if session.CompletedAt.IsZero() {
		session.CompletedAt = now
	}

	res, err := r.collection.InsertOne(ctx, session)
	if err != nil {
		return err
	}
	if oid, ok := res.InsertedID.(bson.ObjectID); ok {
		session.ID = oid
	}
	return nil
}

func (r *focusRepository) FindSessionsByUserID(ctx context.Context, userID bson.ObjectID) ([]models.FocusSession, error) {
	cursor, err := r.collection.Find(ctx, bson.M{"user_id": userID}, options.Find().SetSort(bson.D{{Key: "completed_at", Value: -1}}))
	if err != nil {
		return nil, err
	}
	defer cursor.Close(ctx)

	sessions := make([]models.FocusSession, 0)
	if err := cursor.All(ctx, &sessions); err != nil {
		return nil, err
	}
	return sessions, nil
}

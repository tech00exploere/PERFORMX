package mongodb

import (
	"context"
	"errors"
	"time"

	"performax/backend/internal/models"
	"performax/backend/internal/repositories"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
)

type goalRepository struct {
	collection *mongo.Collection
}

func NewGoalRepository(db *mongo.Database) repositories.GoalRepository {
	if db == nil {
		return nil
	}
	return &goalRepository{collection: db.Collection("goals")}
}

func (r *goalRepository) CreateGoal(ctx context.Context, goal *models.Goal) error {
	now := time.Now().UTC()
	goal.CreatedAt = now
	goal.UpdatedAt = now

	res, err := r.collection.InsertOne(ctx, goal)
	if err != nil {
		return err
	}
	if oid, ok := res.InsertedID.(bson.ObjectID); ok {
		goal.ID = oid
	}
	return nil
}

func (r *goalRepository) FindGoalsByUserID(ctx context.Context, userID bson.ObjectID) ([]models.Goal, error) {
	cursor, err := r.collection.Find(ctx, bson.M{"user_id": userID}, options.Find().SetSort(bson.D{{Key: "created_at", Value: -1}}))
	if err != nil {
		return nil, err
	}
	defer cursor.Close(ctx)

	goals := make([]models.Goal, 0)
	if err := cursor.All(ctx, &goals); err != nil {
		return nil, err
	}
	return goals, nil
}

func (r *goalRepository) FindGoalByIDAndUserID(ctx context.Context, goalID, userID bson.ObjectID) (*models.Goal, error) {
	var goal models.Goal
	err := r.collection.FindOne(ctx, bson.M{"_id": goalID, "user_id": userID}).Decode(&goal)
	if err != nil {
		if errors.Is(err, mongo.ErrNoDocuments) {
			return nil, errors.New("goal not found")
		}
		return nil, err
	}
	return &goal, nil
}

func (r *goalRepository) IncrementGoalProgress(ctx context.Context, goalID, userID bson.ObjectID, increment int) (*models.Goal, error) {
	goal, err := r.FindGoalByIDAndUserID(ctx, goalID, userID)
	if err != nil {
		return nil, err
	}

	newUnits := goal.CompletedUnits + increment
	if newUnits < 0 {
		newUnits = 0
	}
	if goal.TotalUnits > 0 && newUnits > goal.TotalUnits {
		newUnits = goal.TotalUnits
	}
	isCompleted := newUnits >= goal.TotalUnits

	update := bson.M{
		"$set": bson.M{
			"completed_units": newUnits,
			"is_completed":    isCompleted,
			"updated_at":      time.Now().UTC(),
		},
	}

	var updatedGoal models.Goal
	opts := options.FindOneAndUpdate().SetReturnDocument(options.After)
	err = r.collection.FindOneAndUpdate(ctx, bson.M{"_id": goalID, "user_id": userID}, update, opts).Decode(&updatedGoal)
	if err != nil {
		return nil, err
	}

	return &updatedGoal, nil
}

func (r *goalRepository) DeleteGoal(ctx context.Context, goalID, userID bson.ObjectID) error {
	res, err := r.collection.DeleteOne(ctx, bson.M{"_id": goalID, "user_id": userID})
	if err != nil {
		return err
	}
	if res.DeletedCount == 0 {
		return errors.New("goal not found")
	}
	return nil
}

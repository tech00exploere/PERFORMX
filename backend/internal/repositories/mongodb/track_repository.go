package mongodb

import (
	"context"
	"errors"
	"fmt"
	"math"
	"strings"
	"time"

	"performax/backend/internal/models"
	"performax/backend/internal/repositories"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
)

type trackRepository struct {
	trackersCol    *mongo.Collection
	occurrencesCol *mongo.Collection
	entriesCol     *mongo.Collection
}

func NewTrackRepository(db *mongo.Database) repositories.TrackRepository {
	if db == nil {
		return nil
	}
	return &trackRepository{
		trackersCol:    db.Collection("trackers"),
		occurrencesCol: db.Collection("daily_occurrences"),
		entriesCol:     db.Collection("activity_entries"),
	}
}

func (r *trackRepository) CreateTracker(ctx context.Context, tracker *models.Tracker) error {
	now := time.Now().UTC()
	tracker.CreatedAt = now
	tracker.UpdatedAt = now

	for i := range tracker.Schedules {
		if tracker.Schedules[i].ID.IsZero() {
			tracker.Schedules[i].ID = bson.NewObjectID()
		}
		tracker.Schedules[i].CreatedAt = now
	}

	res, err := r.trackersCol.InsertOne(ctx, tracker)
	if err != nil {
		return err
	}
	if oid, ok := res.InsertedID.(bson.ObjectID); ok {
		tracker.ID = oid
	}
	return nil
}

func (r *trackRepository) FindTrackersByUserID(ctx context.Context, userID bson.ObjectID) ([]models.Tracker, error) {
	cursor, err := r.trackersCol.Find(ctx, bson.M{"user_id": userID, "is_archived": false})
	if err != nil {
		return nil, err
	}
	defer cursor.Close(ctx)

	trackers := make([]models.Tracker, 0)
	if err := cursor.All(ctx, &trackers); err != nil {
		return nil, err
	}
	return trackers, nil
}

func (r *trackRepository) FindTrackerByIDAndUserID(ctx context.Context, trackerID, userID bson.ObjectID) (*models.Tracker, error) {
	var tracker models.Tracker
	err := r.trackersCol.FindOne(ctx, bson.M{"_id": trackerID, "user_id": userID, "is_archived": false}).Decode(&tracker)
	if err != nil {
		if errors.Is(err, mongo.ErrNoDocuments) {
			return nil, errors.New("tracker not found")
		}
		return nil, err
	}
	return &tracker, nil
}

func (r *trackRepository) ArchiveTracker(ctx context.Context, trackerID, userID bson.ObjectID) error {
	res, err := r.trackersCol.UpdateOne(ctx,
		bson.M{"_id": trackerID, "user_id": userID, "is_archived": false},
		bson.M{"$set": bson.M{"is_archived": true, "updated_at": time.Now().UTC()}},
	)
	if err != nil {
		return err
	}
	if res.ModifiedCount == 0 {
		return errors.New("tracker not found")
	}
	return nil
}

func (r *trackRepository) GetOrCreateOccurrence(ctx context.Context, userID, trackerID, scheduleID bson.ObjectID, dateStr string) (*models.DailyOccurrence, error) {
	var occ models.DailyOccurrence
	err := r.occurrencesCol.FindOne(ctx, bson.M{
		"tracker_id":      trackerID,
		"schedule_id":     scheduleID,
		"occurrence_date": dateStr,
	}).Decode(&occ)

	if err == nil {
		hydrated := []models.DailyOccurrence{occ}
		if attachErr := r.attachEntries(ctx, hydrated); attachErr != nil {
			return nil, attachErr
		}
		return &hydrated[0], nil
	}

	if !errors.Is(err, mongo.ErrNoDocuments) {
		return nil, err
	}

	newOcc := models.DailyOccurrence{
		TrackerID:      trackerID,
		ScheduleID:     scheduleID,
		UserID:         userID,
		OccurrenceDate: dateStr,
		Status:         models.StatusPending,
		Entries:        []models.ActivityEntry{},
		CreatedAt:      time.Now().UTC(),
	}

	res, err := r.occurrencesCol.InsertOne(ctx, newOcc)
	if err != nil {
		if mongo.IsDuplicateKeyError(err) {
			if findErr := r.occurrencesCol.FindOne(ctx, bson.M{
				"tracker_id":      trackerID,
				"schedule_id":     scheduleID,
				"occurrence_date": dateStr,
			}).Decode(&occ); findErr != nil {
				return nil, findErr
			}
			hydrated := []models.DailyOccurrence{occ}
			if attachErr := r.attachEntries(ctx, hydrated); attachErr != nil {
				return nil, attachErr
			}
			return &hydrated[0], nil
		}
		return nil, err
	}

	if oid, ok := res.InsertedID.(bson.ObjectID); ok {
		newOcc.ID = oid
	}
	return &newOcc, nil
}

func (r *trackRepository) FindOccurrencesByDate(ctx context.Context, userID bson.ObjectID, dateStr string) ([]models.DailyOccurrence, error) {
	cursor, err := r.occurrencesCol.Find(ctx, bson.M{"user_id": userID, "occurrence_date": dateStr})
	if err != nil {
		return nil, err
	}
	defer cursor.Close(ctx)

	occs := make([]models.DailyOccurrence, 0)
	if err := cursor.All(ctx, &occs); err != nil {
		return nil, err
	}
	if err := r.attachEntries(ctx, occs); err != nil {
		return nil, err
	}
	return occs, nil
}

func (r *trackRepository) FindOccurrencesByMonth(ctx context.Context, userID bson.ObjectID, monthStr string, trackerID *bson.ObjectID) ([]models.DailyOccurrence, error) {
	filter := bson.M{
		"user_id":         userID,
		"occurrence_date": bson.M{"$regex": fmt.Sprintf("^%s-", monthStr)},
	}
	if trackerID != nil {
		filter["tracker_id"] = *trackerID
	}

	cursor, err := r.occurrencesCol.Find(ctx, filter, options.Find().SetSort(bson.D{{Key: "occurrence_date", Value: -1}}))
	if err != nil {
		return nil, err
	}
	defer cursor.Close(ctx)

	occs := make([]models.DailyOccurrence, 0)
	if err := cursor.All(ctx, &occs); err != nil {
		return nil, err
	}
	if err := r.attachEntries(ctx, occs); err != nil {
		return nil, err
	}
	return occs, nil
}

func (r *trackRepository) attachEntries(ctx context.Context, occs []models.DailyOccurrence) error {
	if len(occs) == 0 {
		return nil
	}

	occIDs := make([]bson.ObjectID, 0, len(occs))
	for i := range occs {
		occs[i].Entries = []models.ActivityEntry{}
		if !occs[i].ID.IsZero() {
			occIDs = append(occIDs, occs[i].ID)
		}
	}
	if len(occIDs) == 0 {
		return nil
	}

	cursor, err := r.entriesCol.Find(
		ctx,
		bson.M{"occurrence_id": bson.M{"$in": occIDs}},
		options.Find().SetSort(bson.D{{Key: "created_at", Value: 1}}),
	)
	if err != nil {
		return err
	}
	defer cursor.Close(ctx)

	entries := make([]models.ActivityEntry, 0)
	if err := cursor.All(ctx, &entries); err != nil {
		return err
	}

	byOccurrence := make(map[bson.ObjectID][]models.ActivityEntry, len(occIDs))
	for _, entry := range entries {
		byOccurrence[entry.OccurrenceID] = append(byOccurrence[entry.OccurrenceID], entry)
	}
	for i := range occs {
		if matched, ok := byOccurrence[occs[i].ID]; ok {
			occs[i].Entries = matched
		}
	}
	return nil
}

func (r *trackRepository) ensureOwnedOccurrence(ctx context.Context, userID, occurrenceID bson.ObjectID) error {
	err := r.occurrencesCol.FindOne(ctx, bson.M{
		"_id":     occurrenceID,
		"user_id": userID,
	}).Err()
	if err != nil {
		if errors.Is(err, mongo.ErrNoDocuments) {
			return errors.New("occurrence not found")
		}
		return err
	}
	return nil
}

func (r *trackRepository) LogActivity(ctx context.Context, userID, occurrenceID bson.ObjectID, status models.OccurrenceStatus, measuredVal float64, notes string) error {
	if err := r.ensureOwnedOccurrence(ctx, userID, occurrenceID); err != nil {
		return err
	}

	now := time.Now().UTC()
	entry := models.ActivityEntry{
		OccurrenceID:  occurrenceID,
		UserID:        userID,
		MeasuredValue: measuredVal,
		Notes:         notes,
		CreatedAt:     now,
	}

	if _, err := r.entriesCol.InsertOne(ctx, entry); err != nil {
		return err
	}

	_, err := r.occurrencesCol.UpdateOne(ctx,
		bson.M{"_id": occurrenceID, "user_id": userID},
		bson.M{"$set": bson.M{"status": status}},
	)
	return err
}

func (r *trackRepository) CheckInCheckOut(ctx context.Context, userID, occurrenceID bson.ObjectID, action, notes string) (*models.ActivityEntry, error) {
	if err := r.ensureOwnedOccurrence(ctx, userID, occurrenceID); err != nil {
		return nil, err
	}

	now := time.Now().UTC()
	act := strings.ToLower(strings.TrimSpace(action))

	if act == "check_in" {
		var existingOpen models.ActivityEntry
		openErr := r.entriesCol.FindOne(ctx, bson.M{
			"occurrence_id":  occurrenceID,
			"user_id":        userID,
			"check_in_time":  bson.M{"$ne": nil},
			"check_out_time": nil,
		}).Decode(&existingOpen)
		if openErr == nil {
			return nil, errors.New("occurrence already has an open check-in")
		}
		if !errors.Is(openErr, mongo.ErrNoDocuments) {
			return nil, openErr
		}

		entry := models.ActivityEntry{
			OccurrenceID: occurrenceID,
			UserID:       userID,
			CheckInTime:  &now,
			Notes:        notes,
			CreatedAt:    now,
		}
		res, err := r.entriesCol.InsertOne(ctx, entry)
		if err != nil {
			return nil, err
		}
		if oid, ok := res.InsertedID.(bson.ObjectID); ok {
			entry.ID = oid
		}
		if _, err := r.occurrencesCol.UpdateOne(ctx,
			bson.M{"_id": occurrenceID, "user_id": userID, "status": models.StatusPending},
			bson.M{"$set": bson.M{"status": models.StatusPresent}},
		); err != nil {
			return nil, err
		}
		return &entry, nil
	}

	if act == "check_out" {
		var openEntry models.ActivityEntry
		err := r.entriesCol.FindOne(ctx, bson.M{
			"occurrence_id": occurrenceID,
			"user_id":       userID,
			"check_in_time": bson.M{"$ne": nil},
			"check_out_time": nil,
		}).Decode(&openEntry)

		if err != nil {
			if errors.Is(err, mongo.ErrNoDocuments) {
				return nil, errors.New("no open check-in found for this occurrence")
			}
			return nil, err
		}

		openEntry.CheckOutTime = &now
		if notes != "" {
			openEntry.Notes = notes
		}

		_, err = r.entriesCol.UpdateOne(ctx,
			bson.M{"_id": openEntry.ID},
			bson.M{"$set": bson.M{"check_out_time": now, "notes": openEntry.Notes}},
		)
		if err != nil {
			return nil, err
		}
		return &openEntry, nil
	}

	return nil, errors.New("action must be check_in or check_out")
}

func (r *trackRepository) FindLastUserReflection(ctx context.Context, userID bson.ObjectID) (string, error) {
	var entry models.ActivityEntry
	opts := options.FindOne().SetSort(bson.D{{Key: "created_at", Value: -1}})
	err := r.entriesCol.FindOne(ctx, bson.M{"user_id": userID, "notes": bson.M{"$ne": ""}}, opts).Decode(&entry)
	if err != nil {
		return "", err
	}
	return entry.Notes, nil
}

func (r *trackRepository) ComputeConsistencyStreak(ctx context.Context, userID bson.ObjectID, nowLocal time.Time) (int, error) {
	todayStr := nowLocal.Format("2006-01-02")
	windowStart := nowLocal.AddDate(0, 0, -90).Format("2006-01-02")

	cursor, err := r.occurrencesCol.Find(ctx, bson.M{
		"user_id":         userID,
		"occurrence_date": bson.M{"$gte": windowStart, "$lte": todayStr},
	})
	if err != nil {
		return 0, err
	}
	defer cursor.Close(ctx)

	rows := make([]models.DailyOccurrence, 0)
	if err := cursor.All(ctx, &rows); err != nil {
		return 0, err
	}

	type dayStatus struct {
		hasDone   bool
		hasAbsent bool
	}
	byDate := make(map[string]dayStatus)
	for _, r := range rows {
		st := byDate[r.OccurrenceDate]
		if r.Status == models.StatusPresent || r.Status == models.StatusLate {
			st.hasDone = true
		} else if r.Status == models.StatusAbsent {
			st.hasAbsent = true
		}
		byDate[r.OccurrenceDate] = st
	}

	streak := 0
	for offset := 0; offset < 90; offset++ {
		dayStr := nowLocal.AddDate(0, 0, -offset).Format("2006-01-02")
		st, exists := byDate[dayStr]
		if !exists {
			continue
		}
		if offset == 0 && !st.hasDone && !st.hasAbsent {
			continue
		}
		if st.hasAbsent || !st.hasDone {
			break
		}
		streak++
	}
	return streak, nil
}

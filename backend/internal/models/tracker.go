package models

import (
	"fmt"
	"strings"
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"
)

// TrackerType defines whether the tracker is attendance-based or habit-based
type TrackerType string

const (
	TrackerTypeAttendance TrackerType = "attendance"
	TrackerTypeHabit      TrackerType = "habit"
)

func (t TrackerType) IsValid() bool {
	return t == TrackerTypeAttendance || t == TrackerTypeHabit
}

// HabitUnit defines the target measurement unit for quantifiable habits
type HabitUnit string

const (
	HabitUnitMinutes  HabitUnit = "minutes"
	HabitUnitHours    HabitUnit = "hours"
	HabitUnitCount    HabitUnit = "count"
	HabitUnitQuantity HabitUnit = "quantity"
)

func (u HabitUnit) IsValid() bool {
	switch u {
	case HabitUnitMinutes, HabitUnitHours, HabitUnitCount, HabitUnitQuantity:
		return true
	default:
		return false
	}
}

// OccurrenceStatus defines daily occurrence completion status
type OccurrenceStatus string

const (
	StatusPending OccurrenceStatus = "pending"
	StatusPresent OccurrenceStatus = "present"
	StatusLate    OccurrenceStatus = "late"
	StatusAbsent  OccurrenceStatus = "absent"
	StatusExcused OccurrenceStatus = "excused"
)

func (s OccurrenceStatus) IsValid() bool {
	switch s {
	case StatusPending, StatusPresent, StatusLate, StatusAbsent, StatusExcused:
		return true
	default:
		return false
	}
}

var validWeekdays = map[string]struct{}{
	"mon": {},
	"tue": {},
	"wed": {},
	"thu": {},
	"fri": {},
	"sat": {},
	"sun": {},
}

// NormalizeWeekdays trims, lowercases, deduplicates, and validates weekday tokens.
func NormalizeWeekdays(raw []string) ([]string, error) {
	if len(raw) == 0 {
		return nil, fmt.Errorf("weekdays must contain at least one valid day (mon..sun)")
	}

	seen := make(map[string]struct{}, len(raw))
	normalized := make([]string, 0, len(raw))
	for _, day := range raw {
		token := strings.ToLower(strings.TrimSpace(day))
		if _, ok := validWeekdays[token]; !ok {
			return nil, fmt.Errorf("invalid weekday %q: allowed values are mon, tue, wed, thu, fri, sat, sun", day)
		}
		if _, dup := seen[token]; dup {
			continue
		}
		seen[token] = struct{}{}
		normalized = append(normalized, token)
	}

	if len(normalized) == 0 {
		return nil, fmt.Errorf("weekdays must contain at least one valid day (mon..sun)")
	}
	return normalized, nil
}

// Tracker definition
type Tracker struct {
	ID             bson.ObjectID       `bson:"_id,omitempty" json:"id"`
	UserID         bson.ObjectID       `bson:"user_id" json:"user_id"`
	Name           string              `bson:"name" json:"name"`
	Category       string              `bson:"category" json:"category"`
	Type           TrackerType         `bson:"type" json:"type"`
	HabitUnit      HabitUnit           `bson:"habit_unit" json:"habit_unit"`
	TargetQuantity float64             `bson:"target_quantity" json:"target_quantity"`
	IconName       string              `bson:"icon_name" json:"icon_name"`
	IsArchived     bool                `bson:"is_archived" json:"is_archived"`
	Schedules      []RecurringSchedule `bson:"schedules,omitempty" json:"schedules,omitempty"`
	Reminders      []ReminderSetting   `bson:"reminders,omitempty" json:"reminders,omitempty"`
	CreatedAt      time.Time           `bson:"created_at" json:"created_at"`
	UpdatedAt      time.Time           `bson:"updated_at" json:"updated_at"`
}

// RecurringSchedule configures weekdays and times for an activity
type RecurringSchedule struct {
	ID        bson.ObjectID `bson:"_id,omitempty" json:"id"`
	TrackerID bson.ObjectID `bson:"tracker_id" json:"tracker_id"`
	Weekdays  string        `bson:"weekdays" json:"weekdays"` // e.g. "mon,tue,wed,thu,fri"
	StartTime string        `bson:"start_time" json:"start_time"`
	EndTime   string        `bson:"end_time" json:"end_time"`
	Timezone  string        `bson:"timezone" json:"timezone"`
	CreatedAt time.Time     `bson:"created_at" json:"created_at"`
}

// DailyOccurrence enforces unique occurrences per schedule day
type DailyOccurrence struct {
	ID             bson.ObjectID    `bson:"_id,omitempty" json:"id"`
	TrackerID      bson.ObjectID    `bson:"tracker_id" json:"tracker_id"`
	ScheduleID     bson.ObjectID    `bson:"schedule_id" json:"schedule_id"`
	UserID         bson.ObjectID    `bson:"user_id" json:"user_id"`
	OccurrenceDate string           `bson:"occurrence_date" json:"occurrence_date"` // YYYY-MM-DD
	Status         OccurrenceStatus `bson:"status" json:"status"`
	DeadlineAt     *time.Time       `bson:"deadline_at,omitempty" json:"deadline_at,omitempty"`
	Entries        []ActivityEntry  `bson:"entries,omitempty" json:"entries,omitempty"`
	CreatedAt      time.Time        `bson:"created_at" json:"created_at"`
}

// ActivityEntry holds check-in/out logs and measured values
type ActivityEntry struct {
	ID            bson.ObjectID `bson:"_id,omitempty" json:"id"`
	OccurrenceID  bson.ObjectID `bson:"occurrence_id" json:"occurrence_id"`
	UserID        bson.ObjectID `bson:"user_id" json:"user_id"`
	MeasuredValue float64       `bson:"measured_value" json:"measured_value"`
	CheckInTime   *time.Time    `bson:"check_in_time,omitempty" json:"check_in_time,omitempty"`
	CheckOutTime  *time.Time    `bson:"check_out_time,omitempty" json:"check_out_time,omitempty"`
	Notes         string        `bson:"notes" json:"notes"`
	CreatedAt     time.Time     `bson:"created_at" json:"created_at"`
}

// ReminderSetting holds custom notification configurations
type ReminderSetting struct {
	ID           bson.ObjectID `bson:"_id,omitempty" json:"id"`
	TrackerID    bson.ObjectID `bson:"tracker_id" json:"tracker_id"`
	ReminderTime string        `bson:"reminder_time" json:"reminder_time"` // "08:30"
	IsEnabled    bool          `bson:"is_enabled" json:"is_enabled"`
	CreatedAt    time.Time     `bson:"created_at" json:"created_at"`
}

// Request and Response DTOs
type CreateTrackerRequest struct {
	Name           string   `json:"name" binding:"required"`
	Category       string   `json:"category"`
	Type           string   `json:"type" binding:"required"` // attendance or habit
	HabitUnit      string   `json:"habit_unit"`
	TargetQuantity float64  `json:"target_quantity"`
	IconName       string   `json:"icon_name"`
	Weekdays       []string `json:"weekdays" binding:"required"` // ["mon", "tue"]
	StartTime      string   `json:"start_time"`
	EndTime        string   `json:"end_time"`
	Timezone       string   `json:"timezone"`
	ReminderTime   string   `json:"reminder_time"`
}

type LogOccurrenceRequest struct {
	OccurrenceID  string  `json:"occurrence_id" binding:"required"`
	Status        string  `json:"status"` // present, late, absent, excused
	MeasuredValue float64 `json:"measured_value"`
	Notes         string  `json:"notes"`
}

type CheckInRequest struct {
	OccurrenceID string `json:"occurrence_id" binding:"required"`
	Action       string `json:"action" binding:"required"` // check_in or check_out
	Notes        string `json:"notes"`
}

type TrackSummaryResponse struct {
	Date                 string  `json:"date"`
	CompletedCount       int     `json:"completed_count"`
	PendingCount         int     `json:"pending_count"`
	TotalTrackedMinutes  int     `json:"total_tracked_minutes"`
	ConsistencyStreak    int     `json:"consistency_streak"`
	AttendancePercentage float64 `json:"attendance_percentage"`
	HabitProgress        float64 `json:"habit_progress"`
}

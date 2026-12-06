package models

import (
	"fmt"
	"strings"
	"time"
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
	ID             uint        `gorm:"primaryKey" json:"id"`
	UserID         uint        `gorm:"not null;index" json:"user_id"`
	Name           string      `gorm:"type:varchar(100);not null" json:"name"`
	Category       string      `gorm:"type:varchar(50);not null;default:'General'" json:"category"`
	Type           TrackerType `gorm:"type:varchar(20);not null;default:'attendance'" json:"type"`
	HabitUnit      HabitUnit   `gorm:"type:varchar(20);default:'count'" json:"habit_unit"`
	TargetQuantity float64     `gorm:"default:1" json:"target_quantity"`
	IconName       string      `gorm:"type:varchar(50);default:'check'" json:"icon_name"`
	IsArchived     bool        `gorm:"default:false" json:"is_archived"`
	CreatedAt      time.Time   `json:"created_at"`
	UpdatedAt      time.Time   `json:"updated_at"`

	Schedules   []RecurringSchedule `gorm:"foreignKey:TrackerID" json:"schedules,omitempty"`
	Occurrences []DailyOccurrence   `gorm:"foreignKey:TrackerID" json:"occurrences,omitempty"`
	Reminders   []ReminderSetting   `gorm:"foreignKey:TrackerID" json:"reminders,omitempty"`
}

// RecurringSchedule configures weekdays and times for an activity
type RecurringSchedule struct {
	ID        uint      `gorm:"primaryKey" json:"id"`
	TrackerID uint      `gorm:"not null;index" json:"tracker_id"`
	Weekdays  string    `gorm:"type:varchar(100);not null" json:"weekdays"` // e.g. "mon,tue,wed,thu,fri"
	StartTime string    `gorm:"type:varchar(10)" json:"start_time"`        // "09:00"
	EndTime   string    `gorm:"type:varchar(10)" json:"end_time"`          // "10:00"
	Timezone  string    `gorm:"type:varchar(50);default:'UTC'" json:"timezone"`
	CreatedAt time.Time `json:"created_at"`
}

// DailyOccurrence enforces unique occurrences per schedule day
type DailyOccurrence struct {
	ID             uint             `gorm:"primaryKey" json:"id"`
	TrackerID      uint             `gorm:"not null;index;uniqueIndex:idx_tracker_schedule_date" json:"tracker_id"`
	ScheduleID     uint             `gorm:"not null;index;uniqueIndex:idx_tracker_schedule_date" json:"schedule_id"`
	OccurrenceDate string           `gorm:"type:varchar(10);not null;index;uniqueIndex:idx_tracker_schedule_date" json:"occurrence_date"` // YYYY-MM-DD
	Status         OccurrenceStatus `gorm:"type:varchar(20);not null;default:'pending'" json:"status"`
	DeadlineAt     *time.Time       `json:"deadline_at,omitempty"`
	CreatedAt      time.Time        `json:"created_at"`

	Entries []ActivityEntry `gorm:"foreignKey:OccurrenceID" json:"entries,omitempty"`
}

// ActivityEntry holds check-in/out logs and measured values
type ActivityEntry struct {
	ID            uint       `gorm:"primaryKey" json:"id"`
	OccurrenceID  uint       `gorm:"not null;index" json:"occurrence_id"`
	UserID        uint       `gorm:"not null;index" json:"user_id"`
	MeasuredValue float64    `gorm:"default:0" json:"measured_value"`
	CheckInTime   *time.Time `json:"check_in_time,omitempty"`
	CheckOutTime  *time.Time `json:"check_out_time,omitempty"`
	Notes         string     `gorm:"type:text" json:"notes"`
	CreatedAt     time.Time  `json:"created_at"`
}

// ReminderSetting holds custom notification configurations
type ReminderSetting struct {
	ID           uint      `gorm:"primaryKey" json:"id"`
	TrackerID    uint      `gorm:"not null;index" json:"tracker_id"`
	ReminderTime string    `gorm:"type:varchar(10);not null" json:"reminder_time"` // "08:30"
	IsEnabled    bool      `gorm:"default:true" json:"is_enabled"`
	CreatedAt    time.Time `json:"created_at"`
}

// Request and Response DTOs
type CreateTrackerRequest struct {
	Name           string    `json:"name" binding:"required"`
	Category       string    `json:"category"`
	Type           string    `json:"type" binding:"required"` // attendance or habit
	HabitUnit      string    `json:"habit_unit"`
	TargetQuantity float64   `json:"target_quantity"`
	IconName       string    `json:"icon_name"`
	Weekdays       []string  `json:"weekdays" binding:"required"` // ["mon", "tue"]
	StartTime      string    `json:"start_time"`
	EndTime        string    `json:"end_time"`
	Timezone       string    `json:"timezone"`
	ReminderTime   string    `json:"reminder_time"`
}

type LogOccurrenceRequest struct {
	OccurrenceID  uint    `json:"occurrence_id" binding:"required"`
	Status        string  `json:"status"` // present, late, absent, excused
	MeasuredValue float64 `json:"measured_value"`
	Notes         string  `json:"notes"`
}

type CheckInRequest struct {
	OccurrenceID uint   `json:"occurrence_id" binding:"required"`
	Action       string `json:"action" binding:"required"` // check_in or check_out
	Notes        string `json:"notes"`
}

type TrackSummaryResponse struct {
	Date                string  `json:"date"`
	CompletedCount      int     `json:"completed_count"`
	PendingCount        int     `json:"pending_count"`
	TotalTrackedMinutes int     `json:"total_tracked_minutes"`
	ConsistencyStreak   int     `json:"consistency_streak"`
	AttendancePercentage float64 `json:"attendance_percentage"`
	HabitProgress       float64 `json:"habit_progress"`
}

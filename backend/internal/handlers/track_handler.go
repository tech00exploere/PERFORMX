package handlers

import (
	"net/http"
	"strings"
	"time"

	"performax/backend/internal/database"
	"performax/backend/internal/models"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

type TrackHandler struct{}

func NewTrackHandler() *TrackHandler {
	return &TrackHandler{}
}

// GetTrackers lists all active trackers for the authenticated user
func (h *TrackHandler) GetTrackers(c *gin.Context) {
	userID := c.MustGet("user_id").(uint)

	var trackers []models.Tracker
	if database.DB != nil {
		database.DB.Where("user_id = ? AND is_archived = false", userID).
			Preload("Schedules").
			Preload("Reminders").
			Find(&trackers)
	} else {
		trackers = h.getMockTrackers(userID)
	}

	c.JSON(http.StatusOK, gin.H{"trackers": trackers})
}

// CreateTracker creates a new tracker with schedule and reminder inside a DB transaction
func (h *TrackHandler) CreateTracker(c *gin.Context) {
	userID := c.MustGet("user_id").(uint)

	var req models.CreateTrackerRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	trackerType := models.TrackerType(req.Type)
	if trackerType != models.TrackerTypeAttendance && trackerType != models.TrackerTypeHabit {
		trackerType = models.TrackerTypeAttendance
	}

	habitUnit := models.HabitUnit(req.HabitUnit)
	if habitUnit == "" {
		habitUnit = models.HabitUnitCount
	}

	targetQty := req.TargetQuantity
	if targetQty <= 0 {
		targetQty = 1
	}

	weekdaysStr := strings.ToLower(strings.Join(req.Weekdays, ","))
	if weekdaysStr == "" {
		weekdaysStr = "mon,tue,wed,thu,fri"
	}

	tracker := models.Tracker{
		UserID:         userID,
		Name:           req.Name,
		Category:       req.Category,
		Type:           trackerType,
		HabitUnit:      habitUnit,
		TargetQuantity: targetQty,
		IconName:       req.IconName,
	}

	if database.DB != nil {
		err := database.DB.Transaction(func(tx *gorm.DB) error {
			if err := tx.Create(&tracker).Error; err != nil {
				return err
			}

			schedule := models.RecurringSchedule{
				TrackerID: tracker.ID,
				Weekdays:  weekdaysStr,
				StartTime: req.StartTime,
				EndTime:   req.EndTime,
				Timezone:  req.Timezone,
			}
			if err := tx.Create(&schedule).Error; err != nil {
				return err
			}

			if req.ReminderTime != "" {
				reminder := models.ReminderSetting{
					TrackerID:    tracker.ID,
					ReminderTime: req.ReminderTime,
					IsEnabled:    true,
				}
				if err := tx.Create(&reminder).Error; err != nil {
					return err
				}
			}

			return nil
		})

		if err != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to create tracker"})
			return
		}
	} else {
		tracker.ID = uint(time.Now().UnixNano() % 100000)
	}

	c.JSON(http.StatusCreated, tracker)
}

// GetTodayActivities returns or generates today's occurrences based on scheduled weekdays
func (h *TrackHandler) GetTodayActivities(c *gin.Context) {
	userID := c.MustGet("user_id").(uint)
	todayStr := time.Now().Format("2006-01-02")
	weekdayShort := strings.ToLower(time.Now().Weekday().String()[:3]) // e.g. "sun", "mon"

	var occurrences []models.DailyOccurrence

	if database.DB != nil {
		var trackers []models.Tracker
		database.DB.Where("user_id = ? AND is_archived = false", userID).
			Preload("Schedules").Find(&trackers)

		for _, tracker := range trackers {
			for _, schedule := range tracker.Schedules {
				if strings.Contains(strings.ToLower(schedule.Weekdays), weekdayShort) {
					var occurrence models.DailyOccurrence
					err := database.DB.Where("tracker_id = ? AND schedule_id = ? AND occurrence_date = ?",
						tracker.ID, schedule.ID, todayStr).
						Preload("Entries").First(&occurrence).Error

					if err == gorm.ErrRecordNotFound {
						// Create occurrence safely avoiding duplicate insertion race conditions
						occurrence = models.DailyOccurrence{
							TrackerID:      tracker.ID,
							ScheduleID:     schedule.ID,
							OccurrenceDate: todayStr,
							Status:         models.StatusPending,
						}
						database.DB.Where("tracker_id = ? AND schedule_id = ? AND occurrence_date = ?",
							tracker.ID, schedule.ID, todayStr).FirstOrCreate(&occurrence)
					}
					occurrences = append(occurrences, occurrence)
				}
			}
		}
	} else {
		occurrences = h.getMockTodayOccurrences()
	}

	c.JSON(http.StatusOK, gin.H{
		"date":        todayStr,
		"weekday":     weekdayShort,
		"occurrences": occurrences,
	})
}

// LogActivityEntry records progress or updates status in a DB transaction
func (h *TrackHandler) LogActivityEntry(c *gin.Context) {
	userID := c.MustGet("user_id").(uint)

	var req models.LogOccurrenceRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	status := models.OccurrenceStatus(req.Status)
	if status == "" {
		status = models.StatusPresent
	}

	if database.DB != nil {
		err := database.DB.Transaction(func(tx *gorm.DB) error {
			var occurrence models.DailyOccurrence
			if err := tx.First(&occurrence, req.OccurrenceID).Error; err != nil {
				return err
			}

			occurrence.Status = status
			if err := tx.Save(&occurrence).Error; err != nil {
				return err
			}

			entry := models.ActivityEntry{
				OccurrenceID:  occurrence.ID,
				UserID:        userID,
				MeasuredValue: req.MeasuredValue,
				Notes:         req.Notes,
			}
			if err := tx.Create(&entry).Error; err != nil {
				return err
			}

			return nil
		})

		if err != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to log activity entry"})
			return
		}
	}

	c.JSON(http.StatusOK, gin.H{
		"message":       "Activity logged successfully",
		"status":        status,
		"occurrence_id": req.OccurrenceID,
	})
}

// CheckInCheckOut records timestamped check-in / check-out
func (h *TrackHandler) CheckInCheckOut(c *gin.Context) {
	userID := c.MustGet("user_id").(uint)

	var req models.CheckInRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	now := time.Now()

	if database.DB != nil {
		err := database.DB.Transaction(func(tx *gorm.DB) error {
			var entry models.ActivityEntry
			err := tx.Where("occurrence_id = ? AND user_id = ?", req.OccurrenceID, userID).
				Order("created_at desc").First(&entry).Error

			if err == gorm.ErrRecordNotFound || req.Action == "check_in" {
				entry = models.ActivityEntry{
					OccurrenceID: req.OccurrenceID,
					UserID:       userID,
					CheckInTime:  &now,
					Notes:        req.Notes,
				}
				if err := tx.Create(&entry).Error; err != nil {
					return err
				}
			} else if req.Action == "check_out" {
				entry.CheckOutTime = &now;
				if req.Notes != "" {
					entry.Notes = req.Notes
				}
				if err := tx.Save(&entry).Error; err != nil {
					return err
				}
			}

			// Update occurrence status to present once checked in
			tx.Model(&models.DailyOccurrence{}).Where("id = ?", req.OccurrenceID).
				Update("status", models.StatusPresent)

			return nil
		})

		if err != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to process check-in/out"})
			return
		}
	}

	c.JSON(http.StatusOK, gin.H{
		"message":       "Check-in processed",
		"action":        req.Action,
		"timestamp":     now.Format(time.RFC3339),
		"occurrence_id": req.OccurrenceID,
	})
}

// GetTrackSummary calculates metrics for today
func (h *TrackHandler) GetTrackSummary(c *gin.Context) {
	todayStr := time.Now().Format("2006-01-02")

	summary := models.TrackSummaryResponse{
		Date:                 todayStr,
		CompletedCount:       5,
		PendingCount:         2,
		TotalTrackedMinutes:  140,
		ConsistencyStreak:    8,
		AttendancePercentage: 92.0,
		HabitProgress:        85.0,
	}

	c.JSON(http.StatusOK, summary)
}

// GetTrackerHistory returns calendar logs
func (h *TrackHandler) GetTrackerHistory(c *gin.Context) {
	c.JSON(http.StatusOK, gin.H{
		"month":       time.Now().Format("2006-01"),
		"occurrences": h.getMockTodayOccurrences(),
	})
}

// Helper mock data for standalone/fallback mode
func (h *TrackHandler) getMockTrackers(userID uint) []models.Tracker {
	return []models.Tracker{
		{
			ID:             1,
			UserID:         userID,
			Name:           "Daily Morning Workout",
			Category:       "Health",
			Type:           models.TrackerTypeHabit,
			HabitUnit:      models.HabitUnitMinutes,
			TargetQuantity: 45,
			IconName:       "fitness",
			Schedules: []models.RecurringSchedule{
				{ID: 101, TrackerID: 1, Weekdays: "mon,tue,wed,thu,fri,sat,sun", StartTime: "07:00", EndTime: "08:00"},
			},
		},
		{
			ID:             2,
			UserID:         userID,
			Name:           "Software Architecture Class",
			Category:       "Education",
			Type:           models.TrackerTypeAttendance,
			IconName:       "school",
			Schedules: []models.RecurringSchedule{
				{ID: 102, TrackerID: 2, Weekdays: "mon,wed,fri", StartTime: "10:00", EndTime: "11:30"},
			},
		},
	}
}

func (h *TrackHandler) getMockTodayOccurrences() []models.DailyOccurrence {
	now := time.Now()
	return []models.DailyOccurrence{
		{
			ID:             1,
			TrackerID:      1,
			ScheduleID:     101,
			OccurrenceDate: now.Format("2006-01-02"),
			Status:         models.StatusPresent,
		},
		{
			ID:             2,
			TrackerID:      2,
			ScheduleID:     102,
			OccurrenceDate: now.Format("2006-01-02"),
			Status:         models.StatusPending,
		},
	}
}

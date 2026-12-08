package handlers

import (
	"errors"
	"math"
	"net/http"
	"strconv"
	"strings"
	"time"
	_ "time/tzdata"

	"performax/backend/internal/middleware"
	"performax/backend/internal/models"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

var (
	errInvalidAction    = errors.New("action must be check_in or check_out")
	errNoOpenCheckIn    = errors.New("no open check-in found for this occurrence")
	errAlreadyCheckedIn = errors.New("occurrence already has an open check-in")
)

type TrackHandler struct {
	db *gorm.DB
}

func NewTrackHandler(db *gorm.DB) *TrackHandler {
	return &TrackHandler{db: db}
}

func resolveRequestLocation(c *gin.Context) (*time.Location, error) {
	if tz := strings.TrimSpace(c.Query("tz")); tz != "" {
		loc, err := time.LoadLocation(tz)
		if err != nil {
			return nil, errors.New("invalid tz parameter")
		}
		return loc, nil
	}

	if offsetStr := strings.TrimSpace(c.Query("tz_offset_minutes")); offsetStr != "" {
		offsetMins, err := strconv.Atoi(offsetStr)
		if err != nil || offsetMins < -720 || offsetMins > 840 {
			return nil, errors.New("invalid tz_offset_minutes parameter")
		}
		return time.FixedZone("Client", offsetMins*60), nil
	}

	return time.UTC, nil
}

func resolveScheduleLocation(scheduleTZ string, fallback *time.Location) *time.Location {
	trimmed := strings.TrimSpace(scheduleTZ)
	if trimmed != "" && !strings.EqualFold(trimmed, "UTC") {
		if loc, err := time.LoadLocation(trimmed); err == nil {
			return loc
		}
	}
	if fallback != nil {
		return fallback
	}
	return time.UTC
}

func (h *TrackHandler) findOwnedOccurrence(tx *gorm.DB, occurrenceID, userID uint) (*models.DailyOccurrence, error) {
	var occurrence models.DailyOccurrence
	err := tx.Joins("JOIN trackers ON trackers.id = daily_occurrences.tracker_id").
		Where("daily_occurrences.id = ? AND trackers.user_id = ? AND trackers.is_archived = false", occurrenceID, userID).
		First(&occurrence).Error
	if err != nil {
		return nil, err
	}
	return &occurrence, nil
}

// GetTrackers lists all active trackers for the authenticated user.
func (h *TrackHandler) GetTrackers(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.db == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	trackers := make([]models.Tracker, 0)
	if err := h.db.Where("user_id = ? AND is_archived = false", userID).
		Preload("Schedules").
		Preload("Reminders").
		Find(&trackers).Error; err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to fetch trackers"})
		return
	}

	c.JSON(http.StatusOK, gin.H{"trackers": trackers})
}

// CreateTracker creates a new tracker with schedule and reminder inside a DB transaction.
func (h *TrackHandler) CreateTracker(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.db == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	var req models.CreateTrackerRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	name := strings.TrimSpace(req.Name)
	if name == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Tracker name cannot be blank"})
		return
	}

	trackerType := models.TrackerType(strings.ToLower(strings.TrimSpace(req.Type)))
	if !trackerType.IsValid() {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid tracker type: must be 'attendance' or 'habit'"})
		return
	}

	rawUnit := strings.ToLower(strings.TrimSpace(req.HabitUnit))
	habitUnit := models.HabitUnitCount
	if rawUnit != "" {
		habitUnit = models.HabitUnit(rawUnit)
		if !habitUnit.IsValid() {
			c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid habit_unit: must be minutes, hours, count, or quantity"})
			return
		}
	}

	if req.TargetQuantity < 0 {
		c.JSON(http.StatusBadRequest, gin.H{"error": "target_quantity cannot be negative"})
		return
	}
	targetQty := req.TargetQuantity
	if targetQty == 0 {
		targetQty = 1
	}

	weekdays, err := models.NormalizeWeekdays(req.Weekdays)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	category := strings.TrimSpace(req.Category)
	if category == "" {
		category = "General"
	}
	iconName := strings.TrimSpace(req.IconName)
	if iconName == "" {
		iconName = "check"
	}
	timezone := strings.TrimSpace(req.Timezone)
	if timezone == "" {
		timezone = "UTC"
	} else if _, tzErr := time.LoadLocation(timezone); tzErr != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid timezone: expected IANA timezone name such as UTC or Asia/Kolkata"})
		return
	}

	tracker := models.Tracker{
		UserID:         userID,
		Name:           name,
		Category:       category,
		Type:           trackerType,
		HabitUnit:      habitUnit,
		TargetQuantity: targetQty,
		IconName:       iconName,
	}

	err = h.db.Transaction(func(tx *gorm.DB) error {
		if err := tx.Create(&tracker).Error; err != nil {
			return err
		}

		schedule := models.RecurringSchedule{
			TrackerID: tracker.ID,
			Weekdays:  strings.Join(weekdays, ","),
			StartTime: strings.TrimSpace(req.StartTime),
			EndTime:   strings.TrimSpace(req.EndTime),
			Timezone:  timezone,
		}
		if err := tx.Create(&schedule).Error; err != nil {
			return err
		}
		tracker.Schedules = []models.RecurringSchedule{schedule}

		if reminderTime := strings.TrimSpace(req.ReminderTime); reminderTime != "" {
			reminder := models.ReminderSetting{
				TrackerID:    tracker.ID,
				ReminderTime: reminderTime,
				IsEnabled:    true,
			}
			if err := tx.Create(&reminder).Error; err != nil {
				return err
			}
			tracker.Reminders = []models.ReminderSetting{reminder}
		}

		return nil
	})
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to create tracker"})
		return
	}

	c.JSON(http.StatusCreated, tracker)
}

// ArchiveTracker soft-archives a tracker owned by the authenticated user.
func (h *TrackHandler) ArchiveTracker(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.db == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	trackerID, err := strconv.ParseUint(c.Param("id"), 10, 64)
	if err != nil || trackerID == 0 {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid tracker ID"})
		return
	}

	res := h.db.Model(&models.Tracker{}).
		Where("id = ? AND user_id = ? AND is_archived = false", uint(trackerID), userID).
		Update("is_archived", true)
	if res.Error != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to archive tracker"})
		return
	}
	if res.RowsAffected == 0 {
		c.JSON(http.StatusNotFound, gin.H{"error": "Tracker not found"})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"message": "Tracker archived",
		"id":      uint(trackerID),
	})
}

// GetTodayActivities returns or generates today's occurrences based on scheduled weekdays.
func (h *TrackHandler) GetTodayActivities(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.db == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	reqLoc, locErr := resolveRequestLocation(c)
	if locErr != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": locErr.Error()})
		return
	}

	nowInReqLoc := time.Now().In(reqLoc)
	todayStr := nowInReqLoc.Format("2006-01-02")
	weekdayShort := strings.ToLower(nowInReqLoc.Weekday().String()[:3])

	var trackers []models.Tracker
	if err := h.db.Where("user_id = ? AND is_archived = false", userID).
		Preload("Schedules").
		Find(&trackers).Error; err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to fetch scheduled trackers"})
		return
	}

	occurrences := make([]models.DailyOccurrence, 0)
	for _, tracker := range trackers {
		for _, schedule := range tracker.Schedules {
			schedLoc := resolveScheduleLocation(schedule.Timezone, reqLoc)
			schedNow := time.Now().In(schedLoc)
			schedDateStr := schedNow.Format("2006-01-02")
			schedWeekday := strings.ToLower(schedNow.Weekday().String()[:3])

			if !scheduleMatchesWeekday(schedule.Weekdays, schedWeekday) {
				continue
			}

			var occurrence models.DailyOccurrence
			err := h.db.Where("tracker_id = ? AND schedule_id = ? AND occurrence_date = ?",
				tracker.ID, schedule.ID, schedDateStr).
				Preload("Entries").
				First(&occurrence).Error

			if errors.Is(err, gorm.ErrRecordNotFound) {
				occurrence = models.DailyOccurrence{
					TrackerID:      tracker.ID,
					ScheduleID:     schedule.ID,
					OccurrenceDate: schedDateStr,
					Status:         models.StatusPending,
				}
				if createErr := h.db.Where("tracker_id = ? AND schedule_id = ? AND occurrence_date = ?",
					tracker.ID, schedule.ID, schedDateStr).
					FirstOrCreate(&occurrence).Error; createErr != nil {
					c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to create daily occurrence"})
					return
				}
			} else if err != nil {
				c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to load daily occurrence"})
				return
			}

			occurrences = append(occurrences, occurrence)
		}
	}

	c.JSON(http.StatusOK, gin.H{
		"date":        todayStr,
		"weekday":     weekdayShort,
		"occurrences": occurrences,
	})
}

func scheduleMatchesWeekday(weekdaysCSV, target string) bool {
	for _, token := range strings.Split(weekdaysCSV, ",") {
		if strings.EqualFold(strings.TrimSpace(token), target) {
			return true
		}
	}
	return false
}

// LogActivityEntry records progress or updates status in a DB transaction for an owned occurrence.
func (h *TrackHandler) LogActivityEntry(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.db == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	var req models.LogOccurrenceRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	if req.MeasuredValue < 0 {
		c.JSON(http.StatusBadRequest, gin.H{"error": "measured_value cannot be negative"})
		return
	}

	rawStatus := strings.ToLower(strings.TrimSpace(req.Status))
	status := models.StatusPresent
	if rawStatus != "" {
		status = models.OccurrenceStatus(rawStatus)
		if !status.IsValid() {
			c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid occurrence status"})
			return
		}
	}

	err := h.db.Transaction(func(tx *gorm.DB) error {
		occurrence, err := h.findOwnedOccurrence(tx, req.OccurrenceID, userID)
		if err != nil {
			return err
		}

		if err := tx.Model(&models.DailyOccurrence{}).
			Where("id = ?", occurrence.ID).
			Update("status", status).Error; err != nil {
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
		if errors.Is(err, gorm.ErrRecordNotFound) {
			c.JSON(http.StatusNotFound, gin.H{"error": "Occurrence not found"})
			return
		}
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to log activity entry"})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"message":       "Activity logged successfully",
		"status":        status,
		"occurrence_id": req.OccurrenceID,
	})
}

// CheckInCheckOut records timestamped check-in / check-out for an owned occurrence.
func (h *TrackHandler) CheckInCheckOut(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.db == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	var req models.CheckInRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	action := strings.ToLower(strings.TrimSpace(req.Action))
	if action != "check_in" && action != "check_out" {
		c.JSON(http.StatusBadRequest, gin.H{"error": errInvalidAction.Error()})
		return
	}

	now := time.Now().UTC()

	err := h.db.Transaction(func(tx *gorm.DB) error {
		occurrence, err := h.findOwnedOccurrence(tx, req.OccurrenceID, userID)
		if err != nil {
			return err
		}

		switch action {
		case "check_in":
			var openEntry models.ActivityEntry
			err := tx.Where("occurrence_id = ? AND user_id = ? AND check_in_time IS NOT NULL AND check_out_time IS NULL",
				occurrence.ID, userID).
				First(&openEntry).Error
			if err == nil {
				return errAlreadyCheckedIn
			}
			if !errors.Is(err, gorm.ErrRecordNotFound) {
				return err
			}

			entry := models.ActivityEntry{
				OccurrenceID: occurrence.ID,
				UserID:       userID,
				CheckInTime:  &now,
				Notes:        req.Notes,
			}
			if err := tx.Create(&entry).Error; err != nil {
				return err
			}

			if occurrence.Status == models.StatusPending {
				if err := tx.Model(&models.DailyOccurrence{}).
					Where("id = ?", occurrence.ID).
					Update("status", models.StatusPresent).Error; err != nil {
					return err
				}
			}

		case "check_out":
			var openEntry models.ActivityEntry
			err := tx.Where("occurrence_id = ? AND user_id = ? AND check_in_time IS NOT NULL AND check_out_time IS NULL",
				occurrence.ID, userID).
				Order("created_at desc").
				First(&openEntry).Error
			if errors.Is(err, gorm.ErrRecordNotFound) {
				return errNoOpenCheckIn
			}
			if err != nil {
				return err
			}

			openEntry.CheckOutTime = &now
			if req.Notes != "" {
				openEntry.Notes = req.Notes
			}
			if err := tx.Save(&openEntry).Error; err != nil {
				return err
			}
		}

		return nil
	})
	if err != nil {
		switch {
		case errors.Is(err, gorm.ErrRecordNotFound):
			c.JSON(http.StatusNotFound, gin.H{"error": "Occurrence not found"})
		case errors.Is(err, errNoOpenCheckIn), errors.Is(err, errAlreadyCheckedIn):
			c.JSON(http.StatusConflict, gin.H{"error": err.Error()})
		case errors.Is(err, errInvalidAction):
			c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		default:
			c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to process check-in/out"})
		}
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"message":       "Check-in/out processed",
		"action":        action,
		"timestamp":     now.Format(time.RFC3339),
		"occurrence_id": req.OccurrenceID,
	})
}

// GetTrackSummary calculates metrics for today for the authenticated user.
func (h *TrackHandler) GetTrackSummary(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.db == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	reqLoc, locErr := resolveRequestLocation(c)
	if locErr != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": locErr.Error()})
		return
	}

	nowLocal := time.Now().In(reqLoc)
	todayStr := nowLocal.Format("2006-01-02")

	var trackers []models.Tracker
	if err := h.db.Where("user_id = ? AND is_archived = false", userID).
		Find(&trackers).Error; err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to load trackers"})
		return
	}
	trackerByID := make(map[uint]models.Tracker, len(trackers))
	for _, t := range trackers {
		trackerByID[t.ID] = t
	}

	var occurrences []models.DailyOccurrence
	if err := h.db.Joins("JOIN trackers ON trackers.id = daily_occurrences.tracker_id").
		Where("trackers.user_id = ? AND trackers.is_archived = false AND daily_occurrences.occurrence_date = ?", userID, todayStr).
		Preload("Entries").
		Find(&occurrences).Error; err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to compute track summary"})
		return
	}

	completedCount := 0
	pendingCount := 0
	totalMinutes := 0
	attPresent := 0
	attResolved := 0
	habitRatioSum := 0.0
	habitCount := 0

	for _, occ := range occurrences {
		switch occ.Status {
		case models.StatusPending:
			pendingCount++
		case models.StatusAbsent:
		default:
			completedCount++
		}

		var measuredSum float64
		for _, entry := range occ.Entries {
			measuredSum += entry.MeasuredValue
			if entry.CheckInTime != nil && entry.CheckOutTime != nil && entry.CheckOutTime.After(*entry.CheckInTime) {
				totalMinutes += int(entry.CheckOutTime.Sub(*entry.CheckInTime).Minutes())
			}
		}

		tracker, known := trackerByID[occ.TrackerID]
		if !known {
			continue
		}

		switch tracker.Type {
		case models.TrackerTypeAttendance:
			switch occ.Status {
			case models.StatusPresent, models.StatusLate:
				attPresent++
				attResolved++
			case models.StatusAbsent:
				attResolved++
			}
		case models.TrackerTypeHabit:
			habitCount++
			if tracker.TargetQuantity > 0 {
				ratio := measuredSum / tracker.TargetQuantity
				if ratio > 1.0 {
					ratio = 1.0
				}
				if ratio > 0 {
					habitRatioSum += ratio
				}
			}
			switch tracker.HabitUnit {
			case models.HabitUnitMinutes:
				totalMinutes += int(math.Round(measuredSum))
			case models.HabitUnitHours:
				totalMinutes += int(math.Round(measuredSum * 60.0))
			}
		}
	}

	attendancePct := 0.0
	if attResolved > 0 {
		attendancePct = (float64(attPresent) / float64(attResolved)) * 100.0
	}

	habitProgress := 0.0
	if habitCount > 0 {
		habitProgress = (habitRatioSum / float64(habitCount)) * 100.0
	}

	streak, streakErr := computeConsistencyStreakForUser(h.db, userID, nowLocal)
	if streakErr != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to compute consistency streak"})
		return
	}

	summary := models.TrackSummaryResponse{
		Date:                 todayStr,
		CompletedCount:       completedCount,
		PendingCount:         pendingCount,
		TotalTrackedMinutes:  totalMinutes,
		ConsistencyStreak:    streak,
		AttendancePercentage: attendancePct,
		HabitProgress:        habitProgress,
	}

	c.JSON(http.StatusOK, summary)
}

func computeConsistencyStreakForUser(db *gorm.DB, userID uint, nowLocal time.Time) (int, error) {
	todayStr := nowLocal.Format("2006-01-02")
	windowStart := nowLocal.AddDate(0, 0, -90).Format("2006-01-02")

	var rows []models.DailyOccurrence
	if err := db.Joins("JOIN trackers ON trackers.id = daily_occurrences.tracker_id").
		Where("trackers.user_id = ? AND trackers.is_archived = false AND daily_occurrences.occurrence_date >= ? AND daily_occurrences.occurrence_date <= ?",
			userID, windowStart, todayStr).
		Find(&rows).Error; err != nil {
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

// GetTrackerHistory returns occurrences for a month (and optional tracker_id) for the authenticated user.
func (h *TrackHandler) GetTrackerHistory(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.db == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	reqLoc, locErr := resolveRequestLocation(c)
	if locErr != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": locErr.Error()})
		return
	}

	monthStr := strings.TrimSpace(c.Query("month"))
	if monthStr == "" {
		monthStr = time.Now().In(reqLoc).Format("2006-01")
	} else {
		if len(monthStr) != 7 {
			c.JSON(http.StatusBadRequest, gin.H{"error": "month must be in YYYY-MM format"})
			return
		}
		if _, err := time.Parse("2006-01", monthStr); err != nil {
			c.JSON(http.StatusBadRequest, gin.H{"error": "month must be in YYYY-MM format"})
			return
		}
	}

	query := h.db.Joins("JOIN trackers ON trackers.id = daily_occurrences.tracker_id").
		Where("trackers.user_id = ? AND trackers.is_archived = false AND daily_occurrences.occurrence_date LIKE ?", userID, monthStr+"-%")

	if rawTrackerID := strings.TrimSpace(c.Query("tracker_id")); rawTrackerID != "" {
		tid, err := strconv.ParseUint(rawTrackerID, 10, 64)
		if err != nil || tid == 0 {
			c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid tracker_id"})
			return
		}
		var ownedTracker models.Tracker
		if err := h.db.Where("id = ? AND user_id = ? AND is_archived = false", uint(tid), userID).
			First(&ownedTracker).Error; err != nil {
			if errors.Is(err, gorm.ErrRecordNotFound) {
				c.JSON(http.StatusNotFound, gin.H{"error": "Tracker not found"})
				return
			}
			c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to verify tracker"})
			return
		}
		query = query.Where("daily_occurrences.tracker_id = ?", uint(tid))
	}

	occurrences := make([]models.DailyOccurrence, 0)
	if err := query.Preload("Entries").
		Order("daily_occurrences.occurrence_date desc, daily_occurrences.id desc").
		Find(&occurrences).Error; err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to load tracker history"})
		return
	}

	var presentCount, lateCount, absentCount, excusedCount, pendingCount int
	for _, occ := range occurrences {
		switch occ.Status {
		case models.StatusPresent:
			presentCount++
		case models.StatusLate:
			lateCount++
		case models.StatusAbsent:
			absentCount++
		case models.StatusExcused:
			excusedCount++
		case models.StatusPending:
			pendingCount++
		}
	}

	var trackers []models.Tracker
	if err := h.db.Where("user_id = ? AND is_archived = false", userID).Find(&trackers).Error; err == nil {
		trackerByID := make(map[uint]models.Tracker, len(trackers))
		for _, t := range trackers {
			trackerByID[t.ID] = t
		}

		type DayStat struct {
			TotalMinutes int            `json:"total_minutes"`
			Categories   map[string]int `json:"categories"`
		}
		dailyTimeStats := make(map[string]*DayStat)

		for _, occ := range occurrences {
			dateKey := occ.OccurrenceDate
			stat, exists := dailyTimeStats[dateKey]
			if !exists {
				stat = &DayStat{
					TotalMinutes: 0,
					Categories:   make(map[string]int),
				}
				dailyTimeStats[dateKey] = stat
			}

			tracker, known := trackerByID[occ.TrackerID]
			catName := "General"
			if known && tracker.Category != "" {
				catName = tracker.Category
			}

			occMins := 0
			for _, entry := range occ.Entries {
				if entry.CheckInTime != nil && entry.CheckOutTime != nil && entry.CheckOutTime.After(*entry.CheckInTime) {
					occMins += int(entry.CheckOutTime.Sub(*entry.CheckInTime).Minutes())
				} else if entry.MeasuredValue > 0 {
					if known && tracker.HabitUnit == models.HabitUnitHours {
						occMins += int(math.Round(entry.MeasuredValue * 60.0))
					} else {
						occMins += int(math.Round(entry.MeasuredValue))
					}
				}
			}

			stat.TotalMinutes += occMins
			if occMins > 0 {
				stat.Categories[catName] += occMins
			}
		}

		c.JSON(http.StatusOK, gin.H{
			"month":            monthStr,
			"occurrences":      occurrences,
			"daily_time_stats": dailyTimeStats,
			"summary": gin.H{
				"total_occurrences": len(occurrences),
				"present_count":     presentCount,
				"late_count":        lateCount,
				"absent_count":      absentCount,
				"excused_count":     excusedCount,
				"pending_count":     pendingCount,
			},
		})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"month":       monthStr,
		"occurrences": occurrences,
		"summary": gin.H{
			"total_occurrences": len(occurrences),
			"present_count":     presentCount,
			"late_count":        lateCount,
			"absent_count":      absentCount,
			"excused_count":     excusedCount,
			"pending_count":     pendingCount,
		},
	})
}

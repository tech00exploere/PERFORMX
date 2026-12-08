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
	"performax/backend/internal/repositories"

	"github.com/gin-gonic/gin"
	"go.mongodb.org/mongo-driver/v2/bson"
)

var (
	errInvalidAction    = errors.New("action must be check_in or check_out")
	errNoOpenCheckIn    = errors.New("no open check-in found for this occurrence")
	errAlreadyCheckedIn = errors.New("occurrence already has an open check-in")
)

type TrackHandler struct {
	trackRepo repositories.TrackRepository
}

func NewTrackHandler(trackRepo repositories.TrackRepository) *TrackHandler {
	return &TrackHandler{trackRepo: trackRepo}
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

// GetTrackers lists all active trackers for the authenticated user.
func (h *TrackHandler) GetTrackers(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.trackRepo == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	trackers, err := h.trackRepo.FindTrackersByUserID(c.Request.Context(), userID)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to fetch trackers"})
		return
	}

	c.JSON(http.StatusOK, gin.H{"trackers": trackers})
}

// CreateTracker creates a new tracker with schedule and reminder inside repository.
func (h *TrackHandler) CreateTracker(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.trackRepo == nil {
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

	schedule := models.RecurringSchedule{
		Weekdays:  strings.Join(weekdays, ","),
		StartTime: strings.TrimSpace(req.StartTime),
		EndTime:   strings.TrimSpace(req.EndTime),
		Timezone:  timezone,
	}

	reminders := make([]models.ReminderSetting, 0)
	if reminderTime := strings.TrimSpace(req.ReminderTime); reminderTime != "" {
		reminders = append(reminders, models.ReminderSetting{
			ReminderTime: reminderTime,
			IsEnabled:    true,
		})
	}

	tracker := models.Tracker{
		UserID:         userID,
		Name:           name,
		Category:       category,
		Type:           trackerType,
		HabitUnit:      habitUnit,
		TargetQuantity: targetQty,
		IconName:       iconName,
		Schedules:      []models.RecurringSchedule{schedule},
		Reminders:      reminders,
	}

	if err := h.trackRepo.CreateTracker(c.Request.Context(), &tracker); err != nil {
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
	if h.trackRepo == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	trackerID, err := bson.ObjectIDFromHex(c.Param("id"))
	if err != nil || trackerID.IsZero() {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid tracker ID"})
		return
	}

	if err := h.trackRepo.ArchiveTracker(c.Request.Context(), trackerID, userID); err != nil {
		if strings.Contains(err.Error(), "not found") {
			c.JSON(http.StatusNotFound, gin.H{"error": "Tracker not found"})
			return
		}
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to archive tracker"})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"message": "Tracker archived",
		"id":      trackerID.Hex(),
	})
}

// GetTodayActivities returns or generates today's occurrences based on scheduled weekdays.
func (h *TrackHandler) GetTodayActivities(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.trackRepo == nil {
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

	trackers, err := h.trackRepo.FindTrackersByUserID(c.Request.Context(), userID)
	if err != nil {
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

			occ, err := h.trackRepo.GetOrCreateOccurrence(c.Request.Context(), userID, tracker.ID, schedule.ID, schedDateStr)
			if err != nil {
				c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to resolve daily occurrence"})
				return
			}
			occurrences = append(occurrences, *occ)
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

// LogActivityEntry records progress or updates status for an owned occurrence.
func (h *TrackHandler) LogActivityEntry(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.trackRepo == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	var req models.LogOccurrenceRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	occID, err := bson.ObjectIDFromHex(req.OccurrenceID)
	if err != nil || occID.IsZero() {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid occurrence_id"})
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

	if err := h.trackRepo.LogActivity(c.Request.Context(), userID, occID, status, req.MeasuredValue, req.Notes); err != nil {
		if strings.Contains(err.Error(), "not found") {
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
	if h.trackRepo == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Database unavailable"})
		return
	}

	var req models.CheckInRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	occID, err := bson.ObjectIDFromHex(req.OccurrenceID)
	if err != nil || occID.IsZero() {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid occurrence_id"})
		return
	}

	action := strings.ToLower(strings.TrimSpace(req.Action))
	if action != "check_in" && action != "check_out" {
		c.JSON(http.StatusBadRequest, gin.H{"error": errInvalidAction.Error()})
		return
	}

	entry, err := h.trackRepo.CheckInCheckOut(c.Request.Context(), userID, occID, action, req.Notes)
	if err != nil {
		if strings.Contains(err.Error(), "not found") {
			c.JSON(http.StatusNotFound, gin.H{"error": "Occurrence not found"})
			return
		}
		if strings.Contains(err.Error(), "no open check-in") || strings.Contains(err.Error(), "already has an open check-in") {
			c.JSON(http.StatusConflict, gin.H{"error": err.Error()})
			return
		}
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to process check-in/out"})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"message":       "Check-in/out processed",
		"action":        action,
		"timestamp":     time.Now().UTC().Format(time.RFC3339),
		"occurrence_id": req.OccurrenceID,
		"entry_id":      entry.ID.Hex(),
	})
}

// GetTrackSummary calculates metrics for today for the authenticated user.
func (h *TrackHandler) GetTrackSummary(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.trackRepo == nil {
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

	trackers, err := h.trackRepo.FindTrackersByUserID(c.Request.Context(), userID)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to load trackers"})
		return
	}
	trackerByID := make(map[bson.ObjectID]models.Tracker, len(trackers))
	for _, t := range trackers {
		trackerByID[t.ID] = t
	}

	occurrences, err := h.trackRepo.FindOccurrencesByDate(c.Request.Context(), userID, todayStr)
	if err != nil {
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

	streak, streakErr := h.trackRepo.ComputeConsistencyStreak(c.Request.Context(), userID, nowLocal)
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

// GetTrackerHistory returns occurrences for a month (and optional tracker_id) for the authenticated user.
func (h *TrackHandler) GetTrackerHistory(c *gin.Context) {
	userID, ok := middleware.UserIDFromContext(c)
	if !ok {
		return
	}
	if h.trackRepo == nil {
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

	var trackerID *bson.ObjectID
	if rawTrackerID := strings.TrimSpace(c.Query("tracker_id")); rawTrackerID != "" {
		tid, err := bson.ObjectIDFromHex(rawTrackerID)
		if err != nil || tid.IsZero() {
			c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid tracker_id"})
			return
		}
		trackerID = &tid
	}

	occurrences, err := h.trackRepo.FindOccurrencesByMonth(c.Request.Context(), userID, monthStr, trackerID)
	if err != nil {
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

	trackers, err := h.trackRepo.FindTrackersByUserID(c.Request.Context(), userID)
	if err == nil {
		trackerByID := make(map[bson.ObjectID]models.Tracker, len(trackers))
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

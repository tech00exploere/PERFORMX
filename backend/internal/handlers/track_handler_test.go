package handlers

import (
	"encoding/json"
	"fmt"
	"net/http"
	"strings"
	"testing"
	"time"

	"performax/backend/internal/middleware"
	"performax/backend/internal/models"

	"github.com/golang-jwt/jwt/v5"
)

func testTokenForUser(t *testing.T, secret string, userID uint) string {
	t.Helper()
	token := jwt.NewWithClaims(jwt.SigningMethodHS256, middleware.AuthClaims{
		UserID: userID,
		RegisteredClaims: jwt.RegisteredClaims{
			ExpiresAt: jwt.NewNumericDate(time.Now().Add(time.Hour)),
		},
	})
	signed, err := token.SignedString([]byte(secret))
	if err != nil {
		t.Fatalf("failed to sign token: %v", err)
	}
	return signed
}

func TestTrackHandler_NilDBFailsClosed(t *testing.T) {
	cfg := testHandlerConfig()
	r := setupTestAPIRouter(cfg, nil)
	token := testTokenForUser(t, cfg.JWTSecret, 1)

	requests := []struct {
		method string
		path   string
		body   interface{}
	}{
		{http.MethodGet, "/api/v1/track/trackers", nil},
		{http.MethodPost, "/api/v1/track/trackers", map[string]interface{}{"name": "Yoga", "type": "habit", "weekdays": []string{"mon"}}},
		{http.MethodDelete, "/api/v1/track/trackers/1", nil},
		{http.MethodGet, "/api/v1/track/today", nil},
		{http.MethodPost, "/api/v1/track/log", map[string]interface{}{"occurrence_id": 1, "status": "present"}},
		{http.MethodPost, "/api/v1/track/checkin", map[string]interface{}{"occurrence_id": 1, "action": "check_in"}},
		{http.MethodGet, "/api/v1/track/summary", nil},
		{http.MethodGet, "/api/v1/track/history", nil},
	}

	for _, tc := range requests {
		w := performJSONRequest(r, tc.method, tc.path, token, tc.body)
		if w.Code != http.StatusServiceUnavailable {
			t.Fatalf("%s %s with nil DB: expected 503, got %d (%s)", tc.method, tc.path, w.Code, w.Body.String())
		}
	}
}

func TestTrackHandler_IntegrationOwnershipValidationAndTransactions(t *testing.T) {
	db := openTestPostgresDB(t)
	cfg := testHandlerConfig()
	r := setupTestAPIRouter(cfg, db)

	_, tokenA := signupTestUser(t, r, "User A", "a@example.com", "Password123")
	_, tokenB := signupTestUser(t, r, "User B", "b@example.com", "Password123")

	todayWeekday := strings.ToLower(time.Now().UTC().Weekday().String()[:3])

	var trackerID uint
	t.Run("create tracker validates inputs and normalizes weekdays", func(t *testing.T) {
		invalidCases := []struct {
			name    string
			payload map[string]interface{}
		}{
			{
				name:    "invalid type",
				payload: map[string]interface{}{"name": "Run", "type": "other", "weekdays": []string{"mon"}},
			},
			{
				name:    "invalid habit_unit",
				payload: map[string]interface{}{"name": "Water", "type": "habit", "habit_unit": "liters", "weekdays": []string{"mon"}},
			},
			{
				name:    "negative target_quantity",
				payload: map[string]interface{}{"name": "Read", "type": "habit", "target_quantity": -5, "weekdays": []string{"mon"}},
			},
			{
				name:    "invalid weekday",
				payload: map[string]interface{}{"name": "Gym", "type": "attendance", "weekdays": []string{"mon", "funday"}},
			},
			{
				name:    "empty weekdays slice",
				payload: map[string]interface{}{"name": "Gym", "type": "attendance", "weekdays": []string{}},
			},
			{
				name:    "invalid timezone",
				payload: map[string]interface{}{"name": "Gym", "type": "attendance", "weekdays": []string{"mon"}, "timezone": "Mars/Olympus"},
			},
		}

		for _, tc := range invalidCases {
			w := performJSONRequest(r, http.MethodPost, "/api/v1/track/trackers", tokenA, tc.payload)
			if w.Code != http.StatusBadRequest {
				t.Fatalf("%s: expected 400, got %d (%s)", tc.name, w.Code, w.Body.String())
			}
		}

		w := performJSONRequest(r, http.MethodPost, "/api/v1/track/trackers", tokenA, map[string]interface{}{
			"name":            "Morning Yoga",
			"type":            "habit",
			"habit_unit":      "minutes",
			"target_quantity": 30,
			"weekdays":        []string{" " + strings.ToUpper(todayWeekday) + " ", todayWeekday, "sun"},
			"start_time":      "07:00",
			"reminder_time":   "06:45",
		})
		if w.Code != http.StatusCreated {
			t.Fatalf("expected 201 creating valid tracker, got %d (%s)", w.Code, w.Body.String())
		}

		var created models.Tracker
		if err := json.Unmarshal(w.Body.Bytes(), &created); err != nil {
			t.Fatalf("failed to decode tracker: %v", err)
		}
		if len(created.Schedules) != 1 || !strings.Contains(created.Schedules[0].Weekdays, todayWeekday) {
			t.Fatalf("expected normalized schedule with %s, got %#v", todayWeekday, created.Schedules)
		}
		trackerID = created.ID
	})

	// Fetch today's occurrence for User A
	todayRes := performJSONRequest(r, http.MethodGet, "/api/v1/track/today", tokenA, nil)
	if todayRes.Code != http.StatusOK {
		t.Fatalf("expected 200 from /track/today, got %d (%s)", todayRes.Code, todayRes.Body.String())
	}
	var todayBody struct {
		Occurrences []models.DailyOccurrence `json:"occurrences"`
	}
	if err := json.Unmarshal(todayRes.Body.Bytes(), &todayBody); err != nil {
		t.Fatalf("failed to decode today response: %v", err)
	}
	if len(todayBody.Occurrences) != 1 {
		t.Fatalf("expected 1 occurrence for User A today, got %d", len(todayBody.Occurrences))
	}
	occID := todayBody.Occurrences[0].ID

	t.Run("cross-user isolation blocks User B from reading or mutating User A data", func(t *testing.T) {
		trackersB := performJSONRequest(r, http.MethodGet, "/api/v1/track/trackers", tokenB, nil)
		if trackersB.Code != http.StatusOK || !strings.Contains(trackersB.Body.String(), `"trackers":[]`) {
			t.Fatalf("expected empty trackers list for User B, got %d (%s)", trackersB.Code, trackersB.Body.String())
		}

		todayB := performJSONRequest(r, http.MethodGet, "/api/v1/track/today", tokenB, nil)
		if todayB.Code != http.StatusOK || !strings.Contains(todayB.Body.String(), `"occurrences":[]`) {
			t.Fatalf("expected empty occurrences for User B, got %d (%s)", todayB.Code, todayB.Body.String())
		}

		logB := performJSONRequest(r, http.MethodPost, "/api/v1/track/log", tokenB, map[string]interface{}{
			"occurrence_id":  occID,
			"status":         "present",
			"measured_value": 15,
		})
		if logB.Code != http.StatusNotFound {
			t.Fatalf("expected 404 when User B logs User A occurrence, got %d (%s)", logB.Code, logB.Body.String())
		}

		checkinB := performJSONRequest(r, http.MethodPost, "/api/v1/track/checkin", tokenB, map[string]interface{}{
			"occurrence_id": occID,
			"action":        "check_in",
		})
		if checkinB.Code != http.StatusNotFound {
			t.Fatalf("expected 404 when User B checks into User A occurrence, got %d (%s)", checkinB.Code, checkinB.Body.String())
		}

		var occ models.DailyOccurrence
		if err := db.Preload("Entries").First(&occ, occID).Error; err != nil {
			t.Fatalf("failed to reload User A occurrence: %v", err)
		}
		if occ.Status != models.StatusPending || len(occ.Entries) != 0 {
			t.Fatalf("User A occurrence was modified by User B! status=%s entries=%d", occ.Status, len(occ.Entries))
		}
	})

	t.Run("check-in/out validation, transaction semantics, and status preservation", func(t *testing.T) {
		// Invalid action -> 400
		invalidAct := performJSONRequest(r, http.MethodPost, "/api/v1/track/checkin", tokenA, map[string]interface{}{
			"occurrence_id": occID,
			"action":        "noop",
		})
		if invalidAct.Code != http.StatusBadRequest {
			t.Fatalf("expected 400 for invalid action, got %d", invalidAct.Code)
		}

		// check_out before check_in -> 409
		earlyOut := performJSONRequest(r, http.MethodPost, "/api/v1/track/checkin", tokenA, map[string]interface{}{
			"occurrence_id": occID,
			"action":        "check_out",
		})
		if earlyOut.Code != http.StatusConflict {
			t.Fatalf("expected 409 for check_out without open check_in, got %d (%s)", earlyOut.Code, earlyOut.Body.String())
		}

		// Invalid log status or negative value -> 400
		badStatus := performJSONRequest(r, http.MethodPost, "/api/v1/track/log", tokenA, map[string]interface{}{
			"occurrence_id": occID,
			"status":        "skipped",
		})
		if badStatus.Code != http.StatusBadRequest {
			t.Fatalf("expected 400 for invalid status, got %d", badStatus.Code)
		}
		negVal := performJSONRequest(r, http.MethodPost, "/api/v1/track/log", tokenA, map[string]interface{}{
			"occurrence_id":  occID,
			"status":         "present",
			"measured_value": -1,
		})
		if negVal.Code != http.StatusBadRequest {
			t.Fatalf("expected 400 for negative measured_value, got %d", negVal.Code)
		}

		// Log an entry with status "late" (check_in_time is nil) -> check_out must STILL reject
		logLate := performJSONRequest(r, http.MethodPost, "/api/v1/track/log", tokenA, map[string]interface{}{
			"occurrence_id":  occID,
			"status":         "late",
			"measured_value": 15,
			"notes":          "Joined late",
		})
		if logLate.Code != http.StatusOK {
			t.Fatalf("expected 200 on log, got %d (%s)", logLate.Code, logLate.Body.String())
		}

		outAfterLogOnly := performJSONRequest(r, http.MethodPost, "/api/v1/track/checkin", tokenA, map[string]interface{}{
			"occurrence_id": occID,
			"action":        "check_out",
		})
		if outAfterLogOnly.Code != http.StatusConflict {
			t.Fatalf("expected 409 when only non-checkin log entry exists, got %d", outAfterLogOnly.Code)
		}

		// Reset status to pending to test pending -> present check_in transition
		if err := db.Model(&models.DailyOccurrence{}).Where("id = ?", occID).Update("status", models.StatusPending).Error; err != nil {
			t.Fatalf("failed to reset occurrence status: %v", err)
		}

		inRes := performJSONRequest(r, http.MethodPost, "/api/v1/track/checkin", tokenA, map[string]interface{}{
			"occurrence_id": occID,
			"action":        "check_in",
		})
		if inRes.Code != http.StatusOK {
			t.Fatalf("expected 200 on check_in, got %d (%s)", inRes.Code, inRes.Body.String())
		}

		// Second open check_in -> 409
		dupIn := performJSONRequest(r, http.MethodPost, "/api/v1/track/checkin", tokenA, map[string]interface{}{
			"occurrence_id": occID,
			"action":        "check_in",
		})
		if dupIn.Code != http.StatusConflict {
			t.Fatalf("expected 409 on duplicate open check_in, got %d", dupIn.Code)
		}

		// Mark occurrence late, then check_out must preserve "late" rather than overwriting to "present"
		if err := db.Model(&models.DailyOccurrence{}).Where("id = ?", occID).Update("status", models.StatusLate).Error; err != nil {
			t.Fatalf("failed to set late status: %v", err)
		}

		outRes := performJSONRequest(r, http.MethodPost, "/api/v1/track/checkin", tokenA, map[string]interface{}{
			"occurrence_id": occID,
			"action":        "check_out",
			"notes":         "Completed session",
		})
		if outRes.Code != http.StatusOK {
			t.Fatalf("expected 200 on check_out, got %d (%s)", outRes.Code, outRes.Body.String())
		}

		var occ models.DailyOccurrence
		if err := db.Preload("Entries").First(&occ, occID).Error; err != nil {
			t.Fatalf("failed to reload occurrence: %v", err)
		}
		if occ.Status != models.StatusLate {
			t.Fatalf("expected status 'late' to be preserved after check_out, got %q", occ.Status)
		}

		var checkedOutCount int
		for _, e := range occ.Entries {
			if e.CheckInTime != nil && e.CheckOutTime != nil {
				checkedOutCount++
			}
		}
		if checkedOutCount != 1 {
			t.Fatalf("expected 1 closed check-in/out entry, got %d", checkedOutCount)
		}

		// Summary & history reflect User A data and return 0 for User B
		sumA := performJSONRequest(r, http.MethodGet, "/api/v1/track/summary", tokenA, nil)
		if sumA.Code != http.StatusOK {
			t.Fatalf("expected 200 from summary, got %d", sumA.Code)
		}
		var sumData models.TrackSummaryResponse
		if err := json.Unmarshal(sumA.Body.Bytes(), &sumData); err != nil {
			t.Fatalf("failed to decode summary: %v", err)
		}
		if sumData.CompletedCount != 1 {
			t.Fatalf("expected CompletedCount=1 for User A, got %d", sumData.CompletedCount)
		}
		if sumData.TotalTrackedMinutes != 15 {
			t.Fatalf("expected TotalTrackedMinutes=15 from habit log, got %d", sumData.TotalTrackedMinutes)
		}
		if sumData.HabitProgress != 50.0 {
			t.Fatalf("expected HabitProgress=50.0 (15/30 mins), got %v", sumData.HabitProgress)
		}
		if sumData.ConsistencyStreak != 1 {
			t.Fatalf("expected ConsistencyStreak=1, got %d", sumData.ConsistencyStreak)
		}

		sumB := performJSONRequest(r, http.MethodGet, "/api/v1/track/summary", tokenB, nil)
		if sumB.Code != http.StatusOK {
			t.Fatalf("expected 200 from summary for User B, got %d", sumB.Code)
		}
		var sumDataB models.TrackSummaryResponse
		if err := json.Unmarshal(sumB.Body.Bytes(), &sumDataB); err != nil {
			t.Fatalf("failed to decode User B summary: %v", err)
		}
		if sumDataB.CompletedCount != 0 || sumDataB.PendingCount != 0 {
			t.Fatalf("expected zero summary counts for User B, got %#v", sumDataB)
		}

		currentMonth := time.Now().UTC().Format("2006-01")
		histA := performJSONRequest(r, http.MethodGet, fmt.Sprintf("/api/v1/track/history?month=%s&tracker_id=%d", currentMonth, trackerID), tokenA, nil)
		if histA.Code != http.StatusOK {
			t.Fatalf("expected 200 from history for User A, got %d (%s)", histA.Code, histA.Body.String())
		}
		var histBodyA struct {
			Occurrences []models.DailyOccurrence `json:"occurrences"`
			Summary     map[string]int           `json:"summary"`
		}
		if err := json.Unmarshal(histA.Body.Bytes(), &histBodyA); err != nil {
			t.Fatalf("failed to decode User A history: %v", err)
		}
		if len(histBodyA.Occurrences) != 1 || histBodyA.Summary["late_count"] != 1 {
			t.Fatalf("expected 1 late history occurrence for User A, got %#v", histBodyA)
		}

		// Invalid month & cross-user tracker_id checks
		if badMonth := performJSONRequest(r, http.MethodGet, "/api/v1/track/history?month=2026-13", tokenA, nil); badMonth.Code != http.StatusBadRequest {
			t.Fatalf("expected 400 for invalid month, got %d", badMonth.Code)
		}
		if crossHist := performJSONRequest(r, http.MethodGet, fmt.Sprintf("/api/v1/track/history?tracker_id=%d", trackerID), tokenB, nil); crossHist.Code != http.StatusNotFound {
			t.Fatalf("expected 404 for User B requesting User A tracker history, got %d", crossHist.Code)
		}

		histB := performJSONRequest(r, http.MethodGet, "/api/v1/track/history", tokenB, nil)
		if histB.Code != http.StatusOK || !strings.Contains(histB.Body.String(), `"occurrences":[]`) {
			t.Fatalf("expected empty history occurrences for User B, got %d (%s)", histB.Code, histB.Body.String())
		}

		// Archive ownership & success
		if crossDel := performJSONRequest(r, http.MethodDelete, fmt.Sprintf("/api/v1/track/trackers/%d", trackerID), tokenB, nil); crossDel.Code != http.StatusNotFound {
			t.Fatalf("expected 404 when User B archives User A tracker, got %d", crossDel.Code)
		}
		if delA := performJSONRequest(r, http.MethodDelete, fmt.Sprintf("/api/v1/track/trackers/%d", trackerID), tokenA, nil); delA.Code != http.StatusOK {
			t.Fatalf("expected 200 when User A archives tracker, got %d (%s)", delA.Code, delA.Body.String())
		}
		if afterDel := performJSONRequest(r, http.MethodGet, "/api/v1/track/trackers", tokenA, nil); afterDel.Code != http.StatusOK || !strings.Contains(afterDel.Body.String(), `"trackers":[]`) {
			t.Fatalf("expected archived tracker excluded from GET /track/trackers, got %d (%s)", afterDel.Code, afterDel.Body.String())
		}
	})
}

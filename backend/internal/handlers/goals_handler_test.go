package handlers

import (
	"encoding/json"
	"fmt"
	"net/http"
	"testing"
	"time"

	"performax/backend/internal/models"
)

func TestRemainingHandlers_NilDBFailsClosed(t *testing.T) {
	cfg := testHandlerConfig()
	r := setupTestAPIRouter(cfg, nil)
	token := testTokenForUser(t, cfg.JWTSecret, 1)

	cases := []struct {
		method string
		path   string
		body   interface{}
	}{
		{http.MethodGet, "/api/v1/goals", nil},
		{http.MethodPost, "/api/v1/goals", map[string]interface{}{"title": "Goal", "total_units": 5}},
		{http.MethodPatch, "/api/v1/goals/1/increment", nil},
		{http.MethodDelete, "/api/v1/goals/1", nil},
		{http.MethodGet, "/api/v1/focus", nil},
		{http.MethodPost, "/api/v1/focus", map[string]interface{}{"tag_or_goal": "Study", "duration_minutes": 25}},
		{http.MethodGet, "/api/v1/attendance/categories", nil},
		{http.MethodPost, "/api/v1/attendance/categories", map[string]interface{}{"name": "Gym"}},
		{http.MethodGet, "/api/v1/analytics/summary", nil},
	}

	for _, tc := range cases {
		w := performJSONRequest(r, tc.method, tc.path, token, tc.body)
		if w.Code != http.StatusServiceUnavailable {
			t.Fatalf("%s %s with nil DB: expected 503, got %d (%s)", tc.method, tc.path, w.Code, w.Body.String())
		}
	}
}

func TestGoalsHandler_IntegrationOwnershipAndValidation(t *testing.T) {
	db := openTestPostgresDB(t)
	cfg := testHandlerConfig()
	r := setupTestAPIRouter(cfg, db)

	_, tokenA := signupTestUser(t, r, "User A", "ga@example.com", "Password123")
	_, tokenB := signupTestUser(t, r, "User B", "gb@example.com", "Password123")

	badTimeframe := performJSONRequest(r, http.MethodPost, "/api/v1/goals", tokenA, map[string]interface{}{
		"title":       "Read Go",
		"total_units": 3,
		"timeframe":   "decade",
	})
	if badTimeframe.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for invalid timeframe, got %d", badTimeframe.Code)
	}

	createRes := performJSONRequest(r, http.MethodPost, "/api/v1/goals", tokenA, map[string]interface{}{
		"title":       "Read 2 Chapters",
		"total_units": 2,
		"timeframe":   "weekly",
		"deadline":    time.Now().UTC().Add(48 * time.Hour),
	})
	if createRes.Code != http.StatusCreated {
		t.Fatalf("expected 201 creating goal, got %d (%s)", createRes.Code, createRes.Body.String())
	}

	var goal models.Goal
	if err := json.Unmarshal(createRes.Body.Bytes(), &goal); err != nil {
		t.Fatalf("failed to decode goal: %v", err)
	}

	// Non-numeric ID -> 400
	badID := performJSONRequest(r, http.MethodPatch, "/api/v1/goals/abc/increment", tokenA, nil)
	if badID.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for non-numeric goal ID, got %d", badID.Code)
	}

	// Cross-user increment -> 404
	incPath := fmt.Sprintf("/api/v1/goals/%d/increment", goal.ID)
	crossInc := performJSONRequest(r, http.MethodPatch, incPath, tokenB, nil)
	if crossInc.Code != http.StatusNotFound {
		t.Fatalf("expected 404 when User B increments User A goal, got %d", crossInc.Code)
	}

	// Owner increment completes goal at total_units
	inc1 := performJSONRequest(r, http.MethodPatch, incPath, tokenA, nil)
	if inc1.Code != http.StatusOK {
		t.Fatalf("expected 200 on first increment, got %d", inc1.Code)
	}
	inc2 := performJSONRequest(r, http.MethodPatch, incPath, tokenA, map[string]int{"increment_by": 5})
	if inc2.Code != http.StatusOK {
		t.Fatalf("expected 200 on second increment, got %d", inc2.Code)
	}

	var updated models.Goal
	if err := json.Unmarshal(inc2.Body.Bytes(), &updated); err != nil {
		t.Fatalf("failed to decode updated goal: %v", err)
	}
	if updated.CompletedUnits != 2 || !updated.IsCompleted {
		t.Fatalf("expected goal capped at 2 and marked completed, got completed=%d is_completed=%v",
			updated.CompletedUnits, updated.IsCompleted)
	}

	// Focus & Analytics isolation check
	focusRes := performJSONRequest(r, http.MethodPost, "/api/v1/focus", tokenA, map[string]interface{}{
		"tag_or_goal":      "Security Hardening",
		"duration_minutes": 30,
		"type":             "Deep Work",
	})
	if focusRes.Code != http.StatusCreated {
		t.Fatalf("expected 201 logging focus session, got %d (%s)", focusRes.Code, focusRes.Body.String())
	}

	analyticsB := performJSONRequest(r, http.MethodGet, "/api/v1/analytics/summary", tokenB, nil)
	if analyticsB.Code != http.StatusOK {
		t.Fatalf("expected 200 on analytics for User B, got %d", analyticsB.Code)
	}
	var reportB models.AnalyticsReport
	if err := json.Unmarshal(analyticsB.Body.Bytes(), &reportB); err != nil {
		t.Fatalf("failed to decode analytics report: %v", err)
	}
	if reportB.Summary.TotalTargets != 0 || reportB.TotalFocusHours != 0 {
		t.Fatalf("expected zero metrics for User B, got %#v", reportB)
	}
	if len(reportB.WeeklyTrends) != 7 {
		t.Fatalf("expected 7 weekly trend points, got %d", len(reportB.WeeklyTrends))
	}

	analyticsA := performJSONRequest(r, http.MethodGet, "/api/v1/analytics/summary", tokenA, nil)
	if analyticsA.Code != http.StatusOK {
		t.Fatalf("expected 200 on analytics for User A, got %d", analyticsA.Code)
	}
	var reportA models.AnalyticsReport
	if err := json.Unmarshal(analyticsA.Body.Bytes(), &reportA); err != nil {
		t.Fatalf("failed to decode analytics report for User A: %v", err)
	}
	if reportA.Summary.FocusMinutesToday != 30 || reportA.GoalCompletionRate != 100.0 {
		t.Fatalf("unexpected analytics for User A: %#v", reportA)
	}

	// Goal deletion ownership check
	delPath := fmt.Sprintf("/api/v1/goals/%d", goal.ID)
	if crossDel := performJSONRequest(r, http.MethodDelete, delPath, tokenB, nil); crossDel.Code != http.StatusNotFound {
		t.Fatalf("expected 404 when User B deletes User A goal, got %d", crossDel.Code)
	}
	if ownDel := performJSONRequest(r, http.MethodDelete, delPath, tokenA, nil); ownDel.Code != http.StatusOK {
		t.Fatalf("expected 200 when User A deletes own goal, got %d", ownDel.Code)
	}
}

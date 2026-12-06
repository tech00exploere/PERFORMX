package handlers

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/gin-gonic/gin"
)

func setupTrackTestRouter() *gin.Engine {
	gin.SetMode(gin.TestMode)
	r := gin.New()
	handler := NewTrackHandler()

	// Auth middleware mock
	r.Use(func(c *gin.Context) {
		c.Set("user_id", uint(1))
		c.Next()
	})

	api := r.Group("/api/v1/track")
	{
		api.GET("/trackers", handler.GetTrackers)
		api.POST("/trackers", handler.CreateTracker)
		api.GET("/today", handler.GetTodayActivities)
		api.POST("/log", handler.LogActivityEntry)
		api.POST("/checkin", handler.CheckInCheckOut)
		api.GET("/summary", handler.GetTrackSummary)
	}

	return r
}

func TestGetTrackers(t *testing.T) {
	router := setupTrackTestRouter()

	w := httptest.NewRecorder()
	req, _ := http.NewRequest("GET", "/api/v1/track/trackers", nil)
	router.ServeHTTP(w, req)

	if w.Code != http.StatusOK {
		t.Fatalf("Expected status code 200, got %d", w.Code)
	}

	var response map[string]interface{}
	if err := json.Unmarshal(w.Body.Bytes(), &response); err != nil {
		t.Fatalf("Failed to parse response JSON: %v", err)
	}

	if _, ok := response["trackers"]; !ok {
		t.Fatalf("Expected 'trackers' key in JSON response")
	}
}

func TestCreateTrackerValidation(t *testing.T) {
	router := setupTrackTestRouter()

	w := httptest.NewRecorder()
	payload := `{"name": "Morning Yoga", "type": "habit", "weekdays": ["mon", "wed", "fri"]}`
	req, _ := http.NewRequest("POST", "/api/v1/track/trackers", strings.NewReader(payload))
	req.Header.Set("Content-Type", "application/json")
	router.ServeHTTP(w, req)

	if w.Code != http.StatusCreated {
		t.Fatalf("Expected status code 201, got %d", w.Code)
	}
}

func TestGetTrackSummary(t *testing.T) {
	router := setupTrackTestRouter()

	w := httptest.NewRecorder()
	req, _ := http.NewRequest("GET", "/api/v1/track/summary", nil)
	router.ServeHTTP(w, req)

	if w.Code != http.StatusOK {
		t.Fatalf("Expected status code 200, got %d", w.Code)
	}

	var summary map[string]interface{}
	if err := json.Unmarshal(w.Body.Bytes(), &summary); err != nil {
		t.Fatalf("Failed to parse summary response JSON: %v", err)
	}

	if _, ok := summary["attendance_percentage"]; !ok {
		t.Fatalf("Expected 'attendance_percentage' in summary response")
	}
}

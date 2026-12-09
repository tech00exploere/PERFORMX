package services

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"performax/backend/internal/models"
)

func TestDefaultGeminiService_BuildsPromptAndFailsWithoutKey(t *testing.T) {
	service := NewGeminiService("", "", 5)

	ragCtx := models.RAGUserContext{
		UserID:               "6756f1000000000000000001",
		Date:                 "2026-12-07",
		ActiveGoalsCount:     3,
		CompletedGoalsCount:  1,
		TotalFocusHours:      12.5,
		FocusMinutesToday:    45,
		AttendancePercentage: 92.0,
		ConsistencyStreak:    5,
		PendingActivities:    2,
		LastReviewReflection: "Focused on DSA problem solving.",
	}

	_, err := service.GenerateRAGCompletion(context.Background(), "How to improve my streak?", ragCtx)
	if err == nil {
		t.Fatal("expected error when Gemini API key is blank")
	}
	if err.Error() != "Gemini API key is not configured" {
		t.Fatalf("expected 'Gemini API key is not configured' error, got %v", err)
	}
}

func TestDefaultGeminiService_CallsAPIAndHandlesErrors(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if strings.Contains(r.URL.Path, "bad-model") {
			w.WriteHeader(http.StatusNotFound)
			_, _ = w.Write([]byte(`{"error":{"message":"model not found"}}`))
			return
		}
		if !strings.Contains(r.URL.Path, "/v1beta/models/gemini-2.5-flash:generateContent") {
			t.Fatalf("unexpected Gemini path: %s", r.URL.Path)
		}
		if r.URL.Query().Get("key") != "test-gemini-key" {
			t.Fatalf("expected API key query param, got %q", r.URL.Query().Get("key"))
		}

		var body map[string]interface{}
		if err := json.NewDecoder(r.Body).Decode(&body); err != nil {
			t.Fatalf("failed to decode request payload: %v", err)
		}

		_ = json.NewEncoder(w).Encode(map[string]interface{}{
			"candidates": []map[string]interface{}{
				{
					"content": map[string]interface{}{
						"parts": []map[string]string{
							{"text": "Stay focused on your 3 active goals."},
							{"text": "Complete today's 2 pending tasks."},
						},
					},
				},
			},
		})
	}))
	defer srv.Close()

	svc := NewGeminiServiceWithBaseURL("test-gemini-key", "", 5, srv.URL)
	res, err := svc.GenerateRAGCompletion(context.Background(), "What should I prioritize?", models.RAGUserContext{
		Date:              "2026-12-09",
		ActiveGoalsCount:  3,
		PendingActivities: 2,
	})
	if err != nil {
		t.Fatalf("expected successful Gemini completion, got: %v", err)
	}
	if res.Fallback || res.Model != "gemini-2.5-flash" {
		t.Fatalf("unexpected GeminiResult metadata: %+v", res)
	}
	if !strings.Contains(res.Text, "Stay focused") || !strings.Contains(res.Text, "2 pending tasks") {
		t.Fatalf("expected multi-part Gemini reply text, got %q", res.Text)
	}

	badSvc := NewGeminiServiceWithBaseURL("test-gemini-key", "bad-model", 5, srv.URL)
	if _, err := badSvc.GenerateRAGCompletion(context.Background(), "Hello", models.RAGUserContext{Date: "2026-12-09"}); err == nil || !strings.Contains(err.Error(), "404") {
		t.Fatalf("expected error containing status 404 details, got %v", err)
	}
}

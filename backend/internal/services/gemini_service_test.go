package services

import (
	"context"
	"testing"

	"performax/backend/internal/models"
)

func TestDefaultGeminiService_BuildsPromptAndFailsWithoutKey(t *testing.T) {
	service := NewGeminiService("", "gemini-3.8-flash", 5)

	ragCtx := models.RAGUserContext{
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

package models

import "time"

// AIAgentQueryRequest represents incoming user question to the RAG AI Agent
type AIAgentQueryRequest struct {
	Query        string `json:"query" binding:"required"`
	UserTimezone string `json:"user_timezone"`
}

// AIAgentQueryResponse represents RAG-synthesized answer from the AI Agent
type AIAgentQueryResponse struct {
	Query          string          `json:"query"`
	Reply          string          `json:"reply"`
	Suggestions    []string        `json:"suggestions"`
	ContextSources []string        `json:"context_sources"`
	ContextSummary RAGUserContext `json:"context_summary"`
	IsFallback     bool            `json:"is_fallback"`
	Provider       string          `json:"provider"`
	Notice         string          `json:"notice"`
	Timestamp      time.Time       `json:"timestamp"`
}

// RAGUserContext aggregates active user productivity state
type RAGUserContext struct {
	UserID               uint      `json:"user_id"`
	Date                 string    `json:"date"`
	ActiveGoalsCount     int       `json:"active_goals_count"`
	CompletedGoalsCount  int       `json:"completed_goals_count"`
	TotalFocusHours      float64   `json:"total_focus_hours"`
	FocusMinutesToday    int       `json:"focus_minutes_today"`
	AttendancePercentage float64   `json:"attendance_percentage"`
	ConsistencyStreak    int       `json:"consistency_streak"`
	PendingActivities    int       `json:"pending_activities"`
	CompletedActivities  int       `json:"completed_activities"`
	LastReviewReflection string    `json:"last_review_reflection"`
}

package models

type DailyPerformanceSummary struct {
	Score                int     `json:"score"`
	StatusText           string  `json:"status_text"`
	CompletedTargets     int     `json:"completed_targets"`
	TotalTargets         int     `json:"total_targets"`
	FocusMinutesToday    int     `json:"focus_minutes_today"`
	AttendancePercentage float64 `json:"attendance_percentage"`
	CurrentStreakDays    int     `json:"current_streak_days"`
}

type WeeklyTrendPoint struct {
	Day        string  `json:"day"`
	Date       string  `json:"date,omitempty"`
	Score      int     `json:"score"`
	FocusHours float64 `json:"focus_hours"`
}

type AnalyticsReport struct {
	Summary            DailyPerformanceSummary `json:"summary"`
	WeeklyTrends       []WeeklyTrendPoint      `json:"weekly_trends"`
	TotalFocusHours    float64                 `json:"total_focus_hours"`
	GoalCompletionRate float64                 `json:"goal_completion_rate"`
}

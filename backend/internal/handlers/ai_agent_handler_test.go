package handlers

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"performax/backend/internal/middleware"
	"performax/backend/internal/models"
	mongorepo "performax/backend/internal/repositories/mongodb"
	"performax/backend/internal/services"

	"github.com/gin-gonic/gin"
	"go.mongodb.org/mongo-driver/v2/bson"
)

type mockGeminiService struct {
	result *services.GeminiResult
	err    error
}

func (m *mockGeminiService) GenerateRAGCompletion(ctx context.Context, userQuery string, ragCtx models.RAGUserContext) (*services.GeminiResult, error) {
	if m.err != nil {
		return nil, m.err
	}
	return m.result, nil
}

func TestAIAgentDBUnavailable(t *testing.T) {
	gin.SetMode(gin.TestMode)
	r := gin.New()
	handler := NewAIAgentHandler(nil, nil, nil, nil)

	r.Use(func(c *gin.Context) {
		c.Set(middleware.ContextUserIDKey, bson.NewObjectID())
		c.Next()
	})

	r.POST("/api/v1/ai/agent", handler.QueryAgent)

	w := httptest.NewRecorder()
	payload := `{"query": "How can I improve my streak?"}`
	req, _ := http.NewRequest("POST", "/api/v1/ai/agent", strings.NewReader(payload))
	req.Header.Set("Content-Type", "application/json")
	r.ServeHTTP(w, req)

	if w.Code != http.StatusServiceUnavailable {
		t.Fatalf("Expected status code 503 Service Unavailable when repos are nil, got %d", w.Code)
	}
}

func TestAIAgentBlankQueryValidation(t *testing.T) {
	gin.SetMode(gin.TestMode)
	r := gin.New()
	handler := NewAIAgentHandler(nil, nil, nil, nil)

	r.Use(func(c *gin.Context) {
		c.Set(middleware.ContextUserIDKey, bson.NewObjectID())
		c.Next()
	})

	r.POST("/api/v1/ai/agent", handler.QueryAgent)

	w := httptest.NewRecorder()
	payload := `{"query": "   "}`
	req, _ := http.NewRequest("POST", "/api/v1/ai/agent", strings.NewReader(payload))
	req.Header.Set("Content-Type", "application/json")
	r.ServeHTTP(w, req)

	if w.Code != http.StatusBadRequest {
		t.Fatalf("Expected status code 400 Bad Request for blank query, got %d", w.Code)
	}

	var res map[string]interface{}
	_ = json.Unmarshal(w.Body.Bytes(), &res)
	if res["error"] != "Query cannot be blank" {
		t.Fatalf("Expected 'Query cannot be blank' error message, got %v", res["error"])
	}
}

func TestAIAgentGeminiMockCompletion(t *testing.T) {
	mockService := &mockGeminiService{
		result: &services.GeminiResult{
			Text:     "Live Gemini AI coaching recommendation.",
			Model:    "gemini-3.8-flash",
			Fallback: false,
			Notice:   "Live AI response generated via Google Gemini",
		},
	}

	gin.SetMode(gin.TestMode)
	r := gin.New()
	handler := NewAIAgentHandlerWithService(nil, nil, nil, nil, mockService)

	r.Use(func(c *gin.Context) {
		c.Set(middleware.ContextUserIDKey, bson.NewObjectID())
		c.Next()
	})

	r.POST("/api/v1/ai/agent", handler.QueryAgent)

	w := httptest.NewRecorder()
	payload := `{"query": "How can I achieve my goals faster?"}`
	req, _ := http.NewRequest("POST", "/api/v1/ai/agent", strings.NewReader(payload))
	req.Header.Set("Content-Type", "application/json")
	r.ServeHTTP(w, req)

	if w.Code != http.StatusServiceUnavailable {
		t.Fatalf("Expected 503 when repos are nil, got %d", w.Code)
	}
}

func TestAIAgentHandler_IntegrationMongoDBRAGWorkflow(t *testing.T) {
	db := openTestMongoDB(t)
	cfg := testHandlerConfig()
	userRepo := mongorepo.NewUserRepository(db)
	goalRepo := mongorepo.NewGoalRepository(db)
	focusRepo := mongorepo.NewFocusRepository(db)
	trackRepo := mongorepo.NewTrackRepository(db)

	mockService := &mockGeminiService{
		result: &services.GeminiResult{
			Text:     "Live Gemini RAG insight grounded in your 1 active goal and 45m focus.",
			Model:    "gemini-2.5-flash",
			Fallback: false,
			Notice:   "Live AI response generated via Google Gemini",
		},
	}

	user := models.User{Name: "AI Tester", Email: "ai_tester@example.com"}
	if err := userRepo.CreateUser(context.Background(), &user); err != nil {
		t.Fatalf("failed to create user: %v", err)
	}
	if err := goalRepo.CreateGoal(context.Background(), &models.Goal{
		UserID:     user.ID,
		Title:      "Finish AI Integration",
		TotalUnits: 3,
		Timeframe:  "weekly",
	}); err != nil {
		t.Fatalf("failed to seed goal: %v", err)
	}
	if err := focusRepo.CreateSession(context.Background(), &models.FocusSession{
		UserID:          user.ID,
		TagOrGoal:       "RAG Debug",
		DurationMinutes: 45,
		Type:            "Deep Work",
		CompletedAt:     time.Now().UTC(),
	}); err != nil {
		t.Fatalf("failed to seed focus session: %v", err)
	}

	gin.SetMode(gin.TestMode)
	r := gin.New()
	handler := NewAIAgentHandlerWithService(cfg, goalRepo, focusRepo, trackRepo, mockService)
	protected := r.Group("/api/v1/ai")
	protected.Use(middleware.AuthMiddleware(cfg))
	protected.GET("/context", handler.GetRAGContext)
	protected.POST("/agent", handler.QueryAgent)

	token := testTokenForUser(t, cfg.JWTSecret, user.ID)

	ctxRes := performJSONRequest(r, http.MethodGet, "/api/v1/ai/context?tz_offset_minutes=330", token, nil)
	if ctxRes.Code != http.StatusOK {
		t.Fatalf("expected 200 on /ai/context, got %d (%s)", ctxRes.Code, ctxRes.Body.String())
	}
	var ctxBody struct {
		Context models.RAGUserContext `json:"context"`
		Sources []string              `json:"sources"`
	}
	if err := json.Unmarshal(ctxRes.Body.Bytes(), &ctxBody); err != nil {
		t.Fatalf("failed to decode /ai/context: %v", err)
	}
	if ctxBody.Context.UserID != user.ID.Hex() || ctxBody.Context.ActiveGoalsCount != 1 || ctxBody.Context.FocusMinutesToday != 45 {
		t.Fatalf("unexpected RAGUserContext: %+v", ctxBody.Context)
	}

	agentRes := performJSONRequest(r, http.MethodPost, "/api/v1/ai/agent?tz_offset_minutes=330", token, map[string]string{
		"query":         "What should I work on next?",
		"user_timezone": "India Standard Time",
	})
	if agentRes.Code != http.StatusOK {
		t.Fatalf("expected 200 on /ai/agent, got %d (%s)", agentRes.Code, agentRes.Body.String())
	}
	var agentBody models.AIAgentQueryResponse
	if err := json.Unmarshal(agentRes.Body.Bytes(), &agentBody); err != nil {
		t.Fatalf("failed to decode /ai/agent: %v", err)
	}
	if agentBody.IsFallback || agentBody.Provider != "gemini-2.5-flash" || agentBody.ContextSummary.ActiveGoalsCount != 1 {
		t.Fatalf("unexpected AIAgentQueryResponse: %+v", agentBody)
	}
}

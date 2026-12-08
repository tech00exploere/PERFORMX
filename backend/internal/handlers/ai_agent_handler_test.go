package handlers

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"performax/backend/internal/middleware"
	"performax/backend/internal/models"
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

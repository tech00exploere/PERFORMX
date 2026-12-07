package handlers

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/gin-gonic/gin"
)

func TestAIAgentDBUnavailable(t *testing.T) {
	gin.SetMode(gin.TestMode)
	r := gin.New()
	handler := NewAIAgentHandler(nil, nil)

	r.Use(func(c *gin.Context) {
		c.Set("user_id", uint(1))
		c.Next()
	})

	r.POST("/api/v1/ai/agent", handler.QueryAgent)

	w := httptest.NewRecorder()
	payload := `{"query": "How can I improve my streak?"}`
	req, _ := http.NewRequest("POST", "/api/v1/ai/agent", strings.NewReader(payload))
	req.Header.Set("Content-Type", "application/json")
	r.ServeHTTP(w, req)

	if w.Code != http.StatusServiceUnavailable {
		t.Fatalf("Expected status code 503 Service Unavailable when DB is nil, got %d", w.Code)
	}
}

func TestAIAgentBlankQueryValidation(t *testing.T) {
	gin.SetMode(gin.TestMode)
	r := gin.New()
	handler := NewAIAgentHandler(nil, nil)

	r.Use(func(c *gin.Context) {
		c.Set("user_id", uint(1))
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
	json.Unmarshal(w.Body.Bytes(), &res)
	if res["error"] != "Query cannot be blank" {
		t.Fatalf("Expected 'Query cannot be blank' error message, got %v", res["error"])
	}
}

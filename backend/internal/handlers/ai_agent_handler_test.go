package handlers

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/gin-gonic/gin"
)

func setupAIAgentTestRouter() *gin.Engine {
	gin.SetMode(gin.TestMode)
	r := gin.New()
	handler := NewAIAgentHandler(nil)

	// Mock Auth Middleware
	r.Use(func(c *gin.Context) {
		c.Set("user_id", uint(1))
		c.Next()
	})

	api := r.Group("/api/v1/ai")
	{
		api.POST("/agent", handler.QueryAgent)
		api.GET("/context", handler.GetRAGContext)
	}

	return r
}

func TestAIAgentQuery(t *testing.T) {
	router := setupAIAgentTestRouter()

	w := httptest.NewRecorder()
	payload := `{"query": "How can I improve my consistency streak?"}`
	req, _ := http.NewRequest("POST", "/api/v1/ai/agent", strings.NewReader(payload))
	req.Header.Set("Content-Type", "application/json")
	router.ServeHTTP(w, req)

	if w.Code != http.StatusOK {
		t.Fatalf("Expected status code 200, got %d", w.Code)
	}

	var response map[string]interface{}
	if err := json.Unmarshal(w.Body.Bytes(), &response); err != nil {
		t.Fatalf("Failed to parse AI response JSON: %v", err)
	}

	if reply, ok := response["reply"].(string); !ok || !strings.Contains(reply, "Consistency") {
		t.Fatalf("Expected reply containing consistency insight, got %v", response["reply"])
	}

	if suggestions, ok := response["suggestions"].([]interface{}); !ok || len(suggestions) == 0 {
		t.Fatalf("Expected follow-up suggestions in AI response")
	}
}

func TestGetRAGContext(t *testing.T) {
	router := setupAIAgentTestRouter()

	w := httptest.NewRecorder()
	req, _ := http.NewRequest("GET", "/api/v1/ai/context", nil)
	router.ServeHTTP(w, req)

	if w.Code != http.StatusOK {
		t.Fatalf("Expected status code 200, got %d", w.Code)
	}

	var response map[string]interface{}
	if err := json.Unmarshal(w.Body.Bytes(), &response); err != nil {
		t.Fatalf("Failed to parse RAG context response JSON: %v", err)
	}

	if _, ok := response["context"]; !ok {
		t.Fatalf("Expected 'context' key in response")
	}
}

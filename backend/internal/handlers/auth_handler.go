package handlers

import (
	"errors"
	"net/http"
	"net/mail"
	"strings"
	"time"

	"performax/backend/internal/config"
	"performax/backend/internal/middleware"
	"performax/backend/internal/models"
	"performax/backend/internal/repositories"
	"performax/backend/internal/services"

	"github.com/gin-gonic/gin"
	"github.com/golang-jwt/jwt/v5"
	"go.mongodb.org/mongo-driver/v2/bson"
	"golang.org/x/crypto/bcrypt"
)

type AuthHandler struct {
	cfg            *config.Config
	userRepo       repositories.UserRepository
	googleVerifier services.GoogleTokenVerifier
}

func NewAuthHandler(cfg *config.Config, userRepo repositories.UserRepository) *AuthHandler {
	var verifier services.GoogleTokenVerifier
	if cfg != nil {
		clientIDs := cfg.GoogleAllowedClientIDs
		if len(clientIDs) == 0 && strings.TrimSpace(cfg.GoogleWebClientID) != "" {
			clientIDs = []string{cfg.GoogleWebClientID}
		}
		verifier = services.NewGoogleTokenVerifierForClients(clientIDs)
	}
	return &AuthHandler{
		cfg:            cfg,
		userRepo:       userRepo,
		googleVerifier: verifier,
	}
}

func NewAuthHandlerWithVerifier(cfg *config.Config, userRepo repositories.UserRepository, verifier services.GoogleTokenVerifier) *AuthHandler {
	return &AuthHandler{
		cfg:            cfg,
		userRepo:       userRepo,
		googleVerifier: verifier,
	}
}

func (h *AuthHandler) Signup(c *gin.Context) {
	var req models.SignupRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	name := strings.TrimSpace(req.Name)
	if name == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Name cannot be blank"})
		return
	}

	email := strings.TrimSpace(strings.ToLower(req.Email))
	if !isValidEmailAddress(email) {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Please enter a valid email address"})
		return
	}

	if len([]byte(req.Password)) > 72 {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Password must not exceed 72 bytes"})
		return
	}

	if h.userRepo == nil || h.cfg == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Authentication service unavailable"})
		return
	}

	hashedPassword, err := bcrypt.GenerateFromPassword([]byte(req.Password), bcrypt.DefaultCost)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to hash password"})
		return
	}

	pwdStr := string(hashedPassword)
	user := models.User{
		Name:     name,
		Email:    email,
		Password: &pwdStr,
	}

	if err := h.userRepo.CreateUser(c.Request.Context(), &user); err != nil {
		if strings.Contains(err.Error(), "already exists") {
			c.JSON(http.StatusConflict, gin.H{"error": "User with this email already exists"})
			return
		}
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to create user"})
		return
	}

	token, err := h.generateToken(user.ID)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to generate token"})
		return
	}

	c.JSON(http.StatusCreated, models.AuthResponse{
		Token: token,
		User:  user,
	})
}

func (h *AuthHandler) Login(c *gin.Context) {
	var req models.LoginRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	if h.userRepo == nil || h.cfg == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Authentication service unavailable"})
		return
	}

	email := strings.TrimSpace(strings.ToLower(req.Email))
	if !isValidEmailAddress(email) {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Please enter a valid email address"})
		return
	}

	user, err := h.userRepo.FindByEmail(c.Request.Context(), email)
	if err != nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "Invalid email or password"})
		return
	}

	if user.Password == nil || *user.Password == "" {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "This account uses Google Sign-In. Please sign in with Google."})
		return
	}

	if err := bcrypt.CompareHashAndPassword([]byte(*user.Password), []byte(req.Password)); err != nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "Invalid email or password"})
		return
	}

	token, err := h.generateToken(user.ID)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to generate token"})
		return
	}

	c.JSON(http.StatusOK, models.AuthResponse{
		Token: token,
		User:  *user,
	})
}

func (h *AuthHandler) GoogleAuth(c *gin.Context) {
	var req models.GoogleAuthRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}
	if strings.TrimSpace(req.IDToken) == "" && strings.TrimSpace(req.AccessToken) == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Either id_token or access_token is required"})
		return
	}

	if h.userRepo == nil || h.cfg == nil || h.googleVerifier == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Google authentication service unavailable"})
		return
	}

	identity, err := h.googleVerifier.VerifyToken(c.Request.Context(), req.IDToken, req.AccessToken)
	if err != nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": err.Error()})
		return
	}

	normalizedEmail := strings.TrimSpace(strings.ToLower(identity.Email))
	googleSub := strings.TrimSpace(identity.Sub)
	if normalizedEmail == "" || googleSub == "" {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "Verified Google identity is missing required claims"})
		return
	}

	// 1. Search by GoogleID
	user, err := h.userRepo.FindByGoogleID(c.Request.Context(), googleSub)
	if err == nil {
		token, tokenErr := h.generateToken(user.ID)
		if tokenErr != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to generate token"})
			return
		}
		c.JSON(http.StatusOK, models.AuthResponse{Token: token, User: *user})
		return
	}

	// 2. Search by verified Email
	userByEmail, errEmail := h.userRepo.FindByEmail(c.Request.Context(), normalizedEmail)
	if errEmail == nil {
		if linkErr := h.userRepo.LinkGoogleID(c.Request.Context(), userByEmail.ID, googleSub, identity.Picture); linkErr != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to link Google identity"})
			return
		}
		userByEmail.GoogleID = &googleSub
		token, tokenErr := h.generateToken(userByEmail.ID)
		if tokenErr != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to generate token"})
			return
		}
		c.JSON(http.StatusOK, models.AuthResponse{Token: token, User: *userByEmail})
		return
	}

	// 3. Create new Google-only User
	sub := googleSub
	name := strings.TrimSpace(identity.Name)
	if name == "" {
		name = strings.Split(normalizedEmail, "@")[0]
	}

	newUser := models.User{
		Name:      name,
		Email:     normalizedEmail,
		GoogleID:  &sub,
		Password:  nil,
		AvatarURL: strings.TrimSpace(identity.Picture),
	}

	if createErr := h.userRepo.CreateUser(c.Request.Context(), &newUser); createErr != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to create Google user account"})
		return
	}

	token, tokenErr := h.generateToken(newUser.ID)
	if tokenErr != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to generate token"})
		return
	}

	c.JSON(http.StatusOK, models.AuthResponse{
		Token: token,
		User:  newUser,
	})
}

func (h *AuthHandler) generateToken(userID bson.ObjectID) (string, error) {
	if userID.IsZero() || h.cfg == nil || strings.TrimSpace(h.cfg.JWTSecret) == "" {
		return "", errors.New("invalid token generation parameters")
	}

	now := time.Now().UTC()
	claims := middleware.AuthClaims{
		UserID: userID.Hex(),
		RegisteredClaims: jwt.RegisteredClaims{
			Subject:   userID.Hex(),
			IssuedAt:  jwt.NewNumericDate(now),
			ExpiresAt: jwt.NewNumericDate(now.Add(72 * time.Hour)),
		},
	}

	token := jwt.NewWithClaims(jwt.SigningMethodHS256, claims)
	return token.SignedString([]byte(h.cfg.JWTSecret))
}

func isValidEmailAddress(email string) bool {
	if email == "" || strings.ContainsAny(email, " \t\r\n") {
		return false
	}
	parsed, err := mail.ParseAddress(email)
	if err != nil || parsed == nil || parsed.Address != email {
		return false
	}
	atIdx := strings.LastIndex(email, "@")
	if atIdx <= 0 || atIdx >= len(email)-1 {
		return false
	}
	domain := email[atIdx+1:]
	return strings.Contains(domain, ".") && !strings.HasPrefix(domain, ".") && !strings.HasSuffix(domain, ".")
}

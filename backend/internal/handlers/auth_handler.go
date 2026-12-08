package handlers

import (
	"errors"
	"net/http"
	"strconv"
	"strings"
	"time"

	"performax/backend/internal/config"
	"performax/backend/internal/middleware"
	"performax/backend/internal/models"
	"performax/backend/internal/services"

	"github.com/gin-gonic/gin"
	"github.com/golang-jwt/jwt/v5"
	"golang.org/x/crypto/bcrypt"
	"gorm.io/gorm"
)

type AuthHandler struct {
	cfg            *config.Config
	db             *gorm.DB
	googleVerifier services.GoogleTokenVerifier
}

func NewAuthHandler(cfg *config.Config, db *gorm.DB) *AuthHandler {
	var verifier services.GoogleTokenVerifier
	if cfg != nil {
		verifier = services.NewGoogleTokenVerifier(cfg.GoogleWebClientID)
	}
	return &AuthHandler{
		cfg:            cfg,
		db:             db,
		googleVerifier: verifier,
	}
}

func NewAuthHandlerWithVerifier(cfg *config.Config, db *gorm.DB, verifier services.GoogleTokenVerifier) *AuthHandler {
	return &AuthHandler{
		cfg:            cfg,
		db:             db,
		googleVerifier: verifier,
	}
}

func (h *AuthHandler) Signup(c *gin.Context) {
	if h.db == nil || h.cfg == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Authentication service unavailable"})
		return
	}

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

	if len([]byte(req.Password)) > 72 {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Password must not exceed 72 bytes"})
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
		Email:    strings.TrimSpace(strings.ToLower(req.Email)),
		Password: &pwdStr,
	}

	if err := h.db.Create(&user).Error; err != nil {
		if errors.Is(err, gorm.ErrDuplicatedKey) {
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
	if h.db == nil || h.cfg == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Authentication service unavailable"})
		return
	}

	var req models.LoginRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	email := strings.TrimSpace(strings.ToLower(req.Email))

	var user models.User
	if err := h.db.Where("email = ?", email).First(&user).Error; err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			c.JSON(http.StatusUnauthorized, gin.H{"error": "Invalid email or password"})
			return
		}
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to authenticate user"})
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
		User:  user,
	})
}

func (h *AuthHandler) GoogleAuth(c *gin.Context) {
	if h.db == nil || h.cfg == nil || h.googleVerifier == nil {
		c.JSON(http.StatusServiceUnavailable, gin.H{"error": "Google authentication service unavailable"})
		return
	}

	var req models.GoogleAuthRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	identity, err := h.googleVerifier.VerifyToken(c.Request.Context(), req.IDToken, req.AccessToken)
	if err != nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": err.Error()})
		return
	}

	var user models.User
	err = h.db.Transaction(func(tx *gorm.DB) error {
		// 1. Search by GoogleID
		err := tx.Where("google_id = ?", identity.Sub).First(&user).Error
		if err == nil {
			if user.AvatarURL == "" && identity.Picture != "" {
				tx.Model(&user).Update("avatar_url", identity.Picture)
			}
			return nil
		}
		if !errors.Is(err, gorm.ErrRecordNotFound) {
			return err
		}

		// 2. Search by verified Email
		err = tx.Where("email = ?", identity.Email).First(&user).Error
		if err == nil {
			// Link google_id
			sub := identity.Sub
			user.GoogleID = &sub
			if user.AvatarURL == "" && identity.Picture != "" {
				user.AvatarURL = identity.Picture
			}
			return tx.Save(&user).Error
		}
		if !errors.Is(err, gorm.ErrRecordNotFound) {
			return err
		}

		// 3. Create new Google-only User
		sub := identity.Sub
		name := identity.Name
		if name == "" {
			name = strings.Split(identity.Email, "@")[0]
		}

		user = models.User{
			Name:      name,
			Email:     identity.Email,
			GoogleID:  &sub,
			Password:  nil,
			AvatarURL: identity.Picture,
		}

		return tx.Create(&user).Error
	})

	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to resolve Google user account"})
		return
	}

	token, err := h.generateToken(user.ID)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to generate token"})
		return
	}

	c.JSON(http.StatusOK, models.AuthResponse{
		Token: token,
		User:  user,
	})
}

func (h *AuthHandler) generateToken(userID uint) (string, error) {
	if userID == 0 || h.cfg == nil || strings.TrimSpace(h.cfg.JWTSecret) == "" {
		return "", errors.New("invalid token generation parameters")
	}

	now := time.Now().UTC()
	claims := middleware.AuthClaims{
		UserID: userID,
		RegisteredClaims: jwt.RegisteredClaims{
			Subject:   strconv.FormatUint(uint64(userID), 10),
			IssuedAt:  jwt.NewNumericDate(now),
			ExpiresAt: jwt.NewNumericDate(now.Add(72 * time.Hour)),
		},
	}

	token := jwt.NewWithClaims(jwt.SigningMethodHS256, claims)
	return token.SignedString([]byte(h.cfg.JWTSecret))
}

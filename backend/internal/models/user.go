package models

import (
	"time"

	"gorm.io/gorm"
)

type User struct {
	ID        uint           `gorm:"primaryKey" json:"id"`
	Name      string         `gorm:"type:varchar(100);not null" json:"name"`
	Email     string         `gorm:"type:varchar(100);uniqueIndex;not null" json:"email"`
	Password  *string        `gorm:"type:varchar(255)" json:"-"`
	GoogleID  *string        `gorm:"type:varchar(100);uniqueIndex" json:"-"`
	AvatarURL string         `gorm:"type:varchar(500)" json:"avatar_url"`
	CreatedAt time.Time      `json:"created_at"`
	UpdatedAt time.Time      `json:"updated_at"`
	DeletedAt gorm.DeletedAt `gorm:"index" json:"-"`

	Goals         []Goal               `gorm:"foreignKey:UserID" json:"goals,omitempty"`
	FocusSessions []FocusSession       `gorm:"foreignKey:UserID" json:"focus_sessions,omitempty"`
	Categories    []AttendanceCategory `gorm:"foreignKey:UserID" json:"categories,omitempty"`
}

type SignupRequest struct {
	Name     string `json:"name" binding:"required"`
	Email    string `json:"email" binding:"required,email"`
	Password string `json:"password" binding:"required,min=6"`
}

type LoginRequest struct {
	Email    string `json:"email" binding:"required,email"`
	Password string `json:"password" binding:"required"`
}

type GoogleAuthRequest struct {
	IDToken     string `json:"id_token"`
	AccessToken string `json:"access_token"`
}

type AuthResponse struct {
	Token string `json:"token"`
	User  User   `json:"user"`
}

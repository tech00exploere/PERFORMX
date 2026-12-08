package models

import (
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"
)

type User struct {
	ID        bson.ObjectID `bson:"_id,omitempty" json:"id"`
	Name      string        `bson:"name" json:"name"`
	Email     string        `bson:"email" json:"email"`
	Password  *string       `bson:"password,omitempty" json:"-"`
	GoogleID  *string       `bson:"google_id,omitempty" json:"-"`
	AvatarURL string        `bson:"avatar_url,omitempty" json:"avatar_url"`
	CreatedAt time.Time     `bson:"created_at" json:"created_at"`
	UpdatedAt time.Time     `bson:"updated_at" json:"updated_at"`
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

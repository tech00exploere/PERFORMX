# 🚀 Render.com Deployment Guide for PERFORMX Backend API

This guide details how to deploy your Go REST API backend (`performx-api`) to **Render.com** for free using either Render Blueprints (`render.yaml`) or Manual Web Service creation.

---

## ⚠️ Important Fix for "Docker: command not found" Build Error

If Render showed `bash: line 1: Docker: command not found`:
> **Cause:** The word `Docker` was entered into the **Build Command** field.
> **Fix:** Leave the **Build Command** field **COMPLETELY BLANK** (or enter `exit 0`). Render uses your `Dockerfile` automatically to build the container!

---

## 🛠️ Option 1: Automatic Blueprint Deployment (Recommended)

1. Log in to **[Render Dashboard](https://dashboard.render.com/)**.
2. Click **New +** -> **Blueprint**.
3. Connect your GitHub repository: `tech00exploere/PERFORMX`.
4. Render will automatically detect [`render.yaml`](file:///C:/Users/Ritesh%20Kumar/OneDrive/Desktop/performax/render.yaml).
5. Provide the required secrets when prompted:
   - `MONGODB_URI`: `mongodb+srv://workakgec_db_user:YOUR_PASSWORD@cluster0.0pvjmt5.mongodb.net/?retryWrites=true&w=majority`
   - `GEMINI_API_KEY`: `YOUR_GEMINI_API_KEY`
6. Click **Apply**. Render will automatically build the container and launch your backend!

---

## 🛠️ Option 2: Manual Web Service Settings

1. Log in to **[Render Dashboard](https://dashboard.render.com/)**.
2. Click **New +** -> **Web Service**.
3. Select **Build and deploy from a Git repository** and pick `tech00exploere/PERFORMX`.
4. Configure the Web Service settings:
   - **Name:** `performx-api`
   - **Region:** Oregon (or closest region)
   - **Root Directory:** `backend`
   - **Environment:** `Docker`
   - **Dockerfile Path:** `Dockerfile`
   - **Docker Context:** `backend`
   - **Build Command:** *(Leave BLANK — do NOT type Docker here)*
   - **Start Command:** *(Leave BLANK)*
   - **Health Check Path:** `/health`
5. Add the Environment Variables:
   ```env
   PORT=8080
   GIN_MODE=release
   MONGODB_URI=mongodb+srv://workakgec_db_user:YOUR_PASSWORD@cluster0.0pvjmt5.mongodb.net/?retryWrites=true&w=majority
   MONGODB_NAME=performax_db
   JWT_SECRET=performax_super_secret_jwt_key_at_least_32_chars_long
   CORS_ALLOWED_ORIGINS=https://performx.vercel.app,http://localhost:3000
   GEMINI_API_KEY=YOUR_GEMINI_API_KEY
   GEMINI_MODEL=gemini-3.8-flash
   GOOGLE_PROJECT_ID=758111098264
   GOOGLE_PROJECT_NAME=performx
   GOOGLE_WEB_CLIENT_ID=758111098264-webclient.apps.googleusercontent.com
   ```
6. Click **Create Web Service**.

---

## 🌐 Verifying Your Render Deployment

Once deployed, test your API health check:
```powershell
curl.exe https://performx-api.onrender.com/health
```

Expected Response:
```json
{
  "app": "PERFORMX REST API (MongoDB)",
  "database": "mongodb",
  "db_connected": true,
  "db_name": "performax_db",
  "status": "healthy",
  "version": "1.0.0"
}
```

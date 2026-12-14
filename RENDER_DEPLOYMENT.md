# Render.com Deployment Guide for PERFORMX AI Proxy

PERFORMX uses a local-first architecture: all user goals, focus sessions, and daily logs stay on-device in SQLite (Drift), and the backend is a lightweight, zero-database Node.js AI Coach proxy.

## Option 1: Blueprint Deployment (`render.yaml`)

1. Log in to [Render Dashboard](https://dashboard.render.com/).
2. Click **New +** -> **Blueprint** and connect this repository.
3. Render automatically reads [`render.yaml`](file:///C:/Users/Ritesh%20Kumar/OneDrive/Desktop/performax/render.yaml).
4. Set `GEMINI_API_KEY` if you want live Gemini responses (optional — without it, the local rule engine fallback still works).
5. Click **Apply**.

## Option 2: Manual Web Service

1. Click **New +** -> **Web Service**.
2. Configure:
   - **Root Directory:** `backend`
   - **Environment:** `Node`
   - **Build Command:** `npm install`
   - **Start Command:** `node server.js`
   - **Health Check Path:** `/health`
3. Add environment variables:
   - `NODE_ENV=production`
   - `GEMINI_API_KEY=<your-key>` (optional)
   - `GEMINI_MODEL=gemini-2.5-flash`

## Verifying Deployment

```bash
curl https://performx-slcj.onrender.com/health
```

Expected response:

```json
{
  "status": "healthy",
  "service": "PERFORMX Universal AI Proxy",
  "zeroAuth": true,
  "database": "none (local-first)",
  "geminiConfigured": true
}
```

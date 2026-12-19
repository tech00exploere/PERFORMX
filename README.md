# 🚀 PERFORMX — Personal Performance & Growth Platform

> **A Local-First, Zero-Auth Personal Performance Engine built with Flutter, Riverpod, Express.js, and Google Gemini AI.**

---

## 🌟 Overview

**PERFORMX** is an elite, local-first personal performance management platform engineered for software developers, students, and high-performing professionals. It provides a distraction-free environment to set ambitions, execute focused deep-work blocks, measure daily consistency, and receive AI-driven growth coaching.

Built with a **Quiet Luxury** design aesthetic, PERFORMX operates on a closed-loop productivity cycle:

$$\text{Set Goals} \longrightarrow \text{Execute Deep Focus} \longrightarrow \text{Measure Worked Hours} \longrightarrow \text{Compute Harmony Score} \longrightarrow \text{Reflect \& Scale}$$

---

## 🏗️ Technical Architecture

### 1. **Local-First, Zero-Auth Architecture**
- **Zero Login Friction**: Operates as a single-owner on-device platform with no authentication walls or cloud database locks required.
- **Fast Local Storage**: Uses a lightweight JSON persistence engine (`LocalStorageService`) built over `shared_preferences`, with broadcast `StreamController` instances emitting real-time state changes.
- **Data Privacy**: All focus session logs, goal targets, daily reviews, and strategy notes remain 100% private on the local device.

### 2. **Reactive Metrics & Computation Pipeline**
- **Daily Harmony Score (0–100)**: Evaluated in real time by weighting goal completion rate ($70\%$) and daily focus minutes ($30\%$).
- **28-Day Worked Hours Heatmap**: Renders a high-density 1:1 square tile calendar grid starting from Day 1 of the current month with a 3px tight gap.
- **Yellow Darkness Formula**: Tiles dynamically scale color intensity using:
  $$\text{Alpha} = \text{clamp}\left(\frac{\text{workedMins}}{10} \times 0.10, \, 0.18, \, 1.0\right)$$
  - `0 mins` $\rightarrow$ Pure Dark Charcoal (`#0F1115`) unlogged tile.
  - `>0 mins` $\rightarrow$ Continuous amber/gold darkness scaling up to $100\%$ solid gold (`#F59E0B`).

### 3. **RAG AI Coach & Universal Proxy**
- **Backend Architecture**: Node.js / Express.js proxy server (`backend/server.js`) mapping `/api/v1/ai/agent` and `/api/v1/ai/context`.
- **Dynamic Context Injection**: Extracts live user telemetry snapshots (user name, target role, focus minutes today, streak days, goal completion rate, daily review notes) and injects them into **Google Gemini 1.5 Flash** prompts.
- **Resilient Fallback Pipeline**: Automatically cascades through `gemini-1.5-flash`, `gemini-2.0-flash`, `gemini-pro`, and PERFORMX's smart on-device rule engine for $100\%$ uptime guarantees.
- **Compressed Chat History & Daily Auto-Clear**: Message histories are compressed into base64-encoded UTF-8 payloads in local storage. Yesterday's conversation automatically purges at midnight (`00:00`) for a fresh morning slate.

---

## 🎨 Design System (*Quiet Luxury Aesthetic*)

| Token | Hex / Spec | Usage |
| :--- | :--- | :--- |
| **Base Background** | `#0F1115` | Deep Warm Charcoal base canvas |
| **Surface Level 1** | `#181B20` | Specular card containers & bento tiles |
| **Surface Level 2** | `#22262F` | Input fields, active tabs, and badges |
| **Primary Accent** | `#F59E0B` | Warm Gold for Harmony Score rings & active focus timer |
| **Momentum Green**| `#10B981` | Muted Sage for consistency streaks & completed goals |
| **AI Lavender** | `#8B5CF6` | Soft Iris for PERFORMX AI cards & focus history |
| **Specular Border**| `1px #2A2F3A` | Top-lit hairline borders |
| **Typography** | `Plus Jakarta Sans` | Primary UI headers & body typography |
| **Monospace Data**| `JetBrains Mono` | Tabular metrics, timers, and counter badges |

- **Responsive Viewport**: Features a centered `430px` constrained mobile frame with an outer `#090A0D` backdrop on web/desktop viewports.

---

## 📂 Repository Structure

```text
performax/
├── backend/
│   ├── Dockerfile             # Production Dockerfile for Node.js AI Server
│   ├── package.json           # Node.js Express dependencies
│   ├── render.yaml            # Render Web Service configuration
│   └── server.js              # Express AI Proxy with Gemini API & RAG Context Pipeline
├── lib/
│   ├── core/
│   │   ├── network/           # ApiClient (Dio) & ApiEndpoints (Smart Host Detection)
│   │   ├── routing/           # GoRouter route declarations (/notes, /profile, /ai-coach)
│   │   ├── services/          # LocalStorageService (SharedPreferences & Compression)
│   │   └── theme/             # AppColors design tokens & AppTheme styling
│   ├── data/
│   │   └── repositories/      # PerformanceRepository & UserProfile Riverpod Notifiers
│   ├── features/
│   │   ├── ai_agent/          # AICoachScreen, AIAgentNotifier, & RAG models
│   │   ├── analytics/         # AnalyticsScreen (3-Metric Bento Row, Capacity Bars)
│   │   ├── attendance/        # AttendanceScreen & DayDetailBottomSheet
│   │   ├── dashboard/         # DashboardScreen (Harmony Ring, Bento Grid, Evening Review)
│   │   ├── focus_timer/       # FocusTimerScreen (52px Monospace Timer, Radial Glow)
│   │   ├── goals/             # GoalsScreen (Daily/Weekly/Monthly/Yearly Goals)
│   │   ├── notes/             # NotesScreen & NotesNotifier (Full CRUD Operations)
│   │   └── profile/           # ProfileScreen & UserProfileDialog
│   └── shared/                # Models (Goal, FocusSession, UserProfile, Note)
├── Dockerfile                 # Root Dockerfile
├── render.yaml                # Root Render deployment spec
└── pubspec.yaml               # Flutter dependencies (Riverpod 3.0, GoRouter, FlChart)
```

---

## ⚡ Features & Functional Modules

1. 🏠 **Home Dashboard**:
   - Animated `CustomPainter` sweep gradient Harmony Score arc (`_HarmonyRingPainter`).
   - Contextual PERFORMX AI Insight Card with interactive quick-action chips.
   - 2x2 Bento Grid (`Focus Hours`, `Consistency %`, `Goals Achieved`, `Momentum Streak`).
   - Evening Reflection popup for non-judgmental daily pace reviews.

2. 🎯 **Goals & Targets**:
   - Filterable timeframe tabs (**Daily, Weekly, Monthly, Yearly**).
   - Unit completion logging with tabular progress indicators and linear progress bars.

3. ⏱️ **Focus Mode**:
   - Distraction-free countdown timer (`52px` in `JetBrains Mono`).
   - Breathing Warm Gold radial glow animation.
   - Frosted glassmorphism dock (`BackdropFilter` with `ImageFilter.blur`).
   - Modes: Pomodoro (25m), Deep Work (50m), Short Break (5m).

4. 📊 **Track & Consistency Heatmap**:
   - 28-day 1:1 square tile calendar grid aligned from Day 1 of the current month.
   - Continuous yellow darkness formula mapping worked minutes to tile opacity.
   - On-click `DayDetailBottomSheet` itemizing all focus sessions and completed goals for any selected date.

5. 📝 **Notes & Strategy Journal**:
   - Complete CRUD operations (**Create**, **Read**, **Update**, **Delete**).
   - Category tags (*Strategy*, *Ideas*, *Reflections*, *Tasks*, *General*), search bar, and formatted timestamps.

6. 👤 **Personalized User Profile**:
   - Editable fields: Full Name, Email, Target Role, Core Objective/Bio.
   - Avatar style preset selector (*Developer*, *Terminal*, *Psychology*, *Fitness*, *Momentum Bolt*).
   - Dynamic AppBar greeting (*"Good morning, Ritesh 👋"*).

---

## 🛠️ Installation & Local Setup

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`>= 3.44.0`)
- [Node.js](https://nodejs.org/) (`>= 18.0.0`)

### 1. Clone & Install Dependencies
```bash
git clone https://github.com/tech00exploere/PERFORMX.git
cd PERFORMX

# Install Flutter packages
flutter pub get

# Install Backend Node packages
cd backend
npm install
```

### 2. Configure Backend Environment
Create `backend/.env`:
```env
PORT=8080
GEMINI_API_KEY=YOUR_GEMINI_API_KEY
GEMINI_MODEL=gemini-1.5-flash
NODE_ENV=development
```

### 3. Run Locally
```bash
# Start Node.js Backend Proxy (Port 8080)
cd backend
node server.js

# Build and Serve Flutter Release Web App (Port 3000)
flutter build web --release
npx serve build/web -p 3000
```
Open **`http://localhost:3000`** in your browser!

### 4. Build Android Release APK
```bash
flutter build apk --release
```
The compiled APK will be located at:
`build/app/outputs/flutter-apk/app-release.apk`

---

## 🌐 Production Deployment

- **Live Backend Server**: 👉 **[https://performx-slcj.onrender.com/health](https://performx-slcj.onrender.com/health)**
- **GitHub Repository**: 👉 **[https://github.com/tech00exploere/PERFORMX](https://github.com/tech00exploere/PERFORMX)**

---

## 📄 License
Licensed under the [MIT License](LICENSE).

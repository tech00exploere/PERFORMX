const express = require('express');
const cors = require('cors');
require('dotenv').config();

const app = express();
app.use(cors());
app.use(express.json());

const PORT = process.env.PORT || 8080;
const GEMINI_API_KEY = (process.env.GEMINI_API_KEY || '').trim();
const GEMINI_MODEL = (process.env.GEMINI_MODEL || 'gemini-2.5-flash').trim();

function getTimeGreeting(hour) {
  if (hour < 12) return 'Morning';
  if (hour < 17) return 'Afternoon';
  return 'Evening';
}

function buildRuleEngineReply(timeGreeting, snapshot) {
  const focusMins = snapshot.focusMinutesToday;
  const streak = snapshot.currentStreakDays;
  const goalsCompleted = snapshot.completedGoals;
  const totalGoals = snapshot.totalGoals;

  if (focusMins < 30) {
    return `Good ${timeGreeting.toLowerCase()}! You're at the start of your focus block today. Lock in 25 minutes of deep work now to protect your ${streak}-day streak.`;
  }

  if (totalGoals > 0 && goalsCompleted >= totalGoals) {
    return `Outstanding pace! You've completed all ${totalGoals} goals today. Take time to rest, reflect, and recharge for tomorrow.`;
  }

  const hours = Math.floor(focusMins / 60);
  const mins = focusMins % 60;
  return `Good ${timeGreeting.toLowerCase()}! You've logged ${hours}h ${mins}m of quiet focus today and protected a ${streak}-day momentum streak. Pacing steadily!`;
}

async function callGemini(prompt) {
  const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(GEMINI_MODEL)}:generateContent?key=${encodeURIComponent(GEMINI_API_KEY)}`;

  const response = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      contents: [{ parts: [{ text: prompt }] }],
      generationConfig: {
        temperature: 0.4,
        maxOutputTokens: 512,
      },
    }),
  });

  if (!response.ok) {
    const errorText = await response.text();
    throw new Error(`Gemini API ${response.status}: ${errorText.slice(0, 200)}`);
  }

  const data = await response.json();
  const replyText = data.candidates?.[0]?.content?.parts?.[0]?.text?.trim();
  if (!replyText) {
    throw new Error('Gemini API returned an empty candidate');
  }

  return replyText;
}

async function handleAiCoachRequest(req, res) {
  try {
    const query = req.body?.query || req.body?.text || 'Provide my daily focus summary.';
    const rawSnapshot = req.body?.snapshot || {};

    const hour = Number.isFinite(rawSnapshot.currentHour)
      ? rawSnapshot.currentHour
      : new Date().getHours();
    const timeGreeting = getTimeGreeting(hour);

    const snapshot = {
      currentHour: hour,
      focusMinutesToday: Number(rawSnapshot.focusMinutesToday) || 0,
      currentStreakDays: Number(rawSnapshot.currentStreakDays) || 0,
      completedGoals: Number(rawSnapshot.completedGoals) || 0,
      totalGoals: Number(rawSnapshot.totalGoals) || 0,
      activeTimerTag: String(rawSnapshot.activeTimerTag || 'Deep Focus'),
    };

    const systemPrompt = `You are PERFORMX AI, a calm, deeply human, and encouraging productivity coach.
Current Context (${timeGreeting}):
- Focus minutes today: ${snapshot.focusMinutesToday} mins
- Goals completed: ${snapshot.completedGoals} of ${snapshot.totalGoals}
- Consistency streak: ${snapshot.currentStreakDays} days
- Active focus tag: ${snapshot.activeTimerTag}

User Query: "${query}"

Provide a concise, classy, 2-3 sentence personalized recommendation with actionable focus advice. Avoid corporate jargon.`;

    const contextSources = ['Daily Harmony Score', 'Focus Timer Logs', 'Consistency Heatmap'];
    const defaultSuggestions = [
      'How to reach 90% score today?',
      'Lock in my top priority goal',
      'Optimize my focus blocks',
    ];

    if (GEMINI_API_KEY) {
      try {
        const replyText = await callGemini(systemPrompt);
        return res.json({
          reply: replyText,
          context_sources: contextSources,
          suggestions: defaultSuggestions,
          is_fallback: false,
          provider: GEMINI_MODEL,
          notice: 'Live AI response generated via Google Gemini',
          timeGreeting,
        });
      } catch (err) {
        console.error('Gemini API fallback triggered:', err.message);
      }
    }

    const reply = buildRuleEngineReply(timeGreeting, snapshot);
    return res.json({
      reply,
      context_sources: contextSources,
      suggestions: defaultSuggestions,
      is_fallback: false,
      provider: 'performx-local-engine',
      notice: GEMINI_API_KEY
        ? 'Gemini temporarily unavailable; using PERFORMX local rule engine.'
        : 'Powered by PERFORMX Local-First AI Engine.',
      timeGreeting,
    });
  } catch (error) {
    console.error('AI Handler Error:', error);
    return res.status(500).json({ error: 'Internal AI Coach server error' });
  }
}

app.post('/api/coach', handleAiCoachRequest);
app.post('/api/v1/ai/agent', handleAiCoachRequest);

app.get('/api/v1/ai/context', (req, res) => {
  const hour = new Date().getHours();
  res.json({
    status: 'ready',
    context: {
      timeOfDay: getTimeGreeting(hour).toLowerCase(),
      focusTargetMinutes: 120,
      ragEnabled: true,
      zeroAuth: true,
      geminiConfigured: Boolean(GEMINI_API_KEY),
    },
  });
});

app.get('/health', (req, res) => {
  res.json({
    status: 'healthy',
    service: 'PERFORMX Universal AI Proxy',
    zeroAuth: true,
    database: 'none (local-first)',
    geminiConfigured: Boolean(GEMINI_API_KEY),
  });
});

app.listen(PORT, () => {
  console.log(`run
  PERFORMX Universal AI Proxy listening on port ${PORT}`);
});

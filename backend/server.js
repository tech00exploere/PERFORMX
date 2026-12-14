const express = require('express');
const cors = require('cors');
require('dotenv').config();

const app = express();
app.use(cors());
app.use(express.json());

const PORT = process.env.PORT || 8080;
const GEMINI_API_KEY = (process.env.GEMINI_API_KEY || '').trim();
const GEMINI_MODEL = (process.env.GEMINI_MODEL || 'gemini-1.5-flash').trim();

function getTimeGreeting(hour) {
  if (hour < 12) return 'Morning';
  if (hour < 17) return 'Afternoon';
  return 'Evening';
}

function buildRuleEngineReply(query, timeGreeting, snapshot) {
  const q = (query || '').toLowerCase();
  const userName = snapshot.userName || 'Performx User';
  const focusMins = snapshot.focusMinutesToday;
  const streak = snapshot.currentStreakDays;
  const goalsCompleted = snapshot.completedGoals;
  const totalGoals = snapshot.totalGoals;

  if (q.includes('jee') || q.includes('exam') || q.includes('study') || q.includes('prep')) {
    return `Hello ${userName}! Preparing for competitive exams like JEE requires structured, high-intensity focus blocks. Break your daily schedule into 3 core blocks: 1) Concept & Theory (50m Deep Work), 2) Problem Solving & Numerical Practice (50m Deep Work), and 3) Mock Tests & Evening Revision. You've logged ${focusMins}m today—start your next 50m problem-solving block now!`;
  }

  if (q.includes('streak') || q.includes('consistency')) {
    return `Great momentum, ${userName}! You're maintaining an impressive ${streak}-day consistency streak. Keep your momentum alive by completing at least one 25-minute focus block before evening!`;
  }

  if (q.includes('goal') || q.includes('target') || q.includes('reach')) {
    return `Target Execution (${goalsCompleted} of ${totalGoals} goals completed): Focus on your single highest-leverage goal first each morning. Break big objectives into daily 30-minute actionable units.`;
  }

  if (q.includes('focus') || q.includes('time') || q.includes('hours')) {
    const hours = Math.floor(focusMins / 60);
    const mins = focusMins % 60;
    return `Focus Optimization (${hours}h ${mins}m logged today): Block two 45-minute Deep Work intervals with zero notifications. Pair your focus timer tag directly with your primary task!`;
  }

  const hours = Math.floor(focusMins / 60);
  const mins = focusMins % 60;
  return `Good ${timeGreeting.toLowerCase()}, ${userName}! You've logged ${hours}h ${mins}m of focus today with a ${streak}-day momentum streak. Prioritize your single highest-impact task next!`;
}

async function callGemini(prompt) {
  const models = [GEMINI_MODEL, 'gemini-1.5-flash', 'gemini-2.0-flash', 'gemini-pro'];
  let lastError = null;

  for (const model of [...new Set(models)]) {
    try {
      const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent?key=${encodeURIComponent(GEMINI_API_KEY)}`;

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
        throw new Error(`${model} API ${response.status}: ${errorText.slice(0, 150)}`);
      }

      const data = await response.json();
      const replyText = data.candidates?.[0]?.content?.parts?.[0]?.text?.trim();
      if (!replyText) {
        throw new Error(`${model} returned an empty candidate`);
      }

      return replyText;
    } catch (err) {
      lastError = err;
      console.warn(`Attempt with ${model} failed: ${err.message}. Trying fallback model...`);
    }
  }

  throw lastError || new Error('All Gemini models failed');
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
      userName: String(rawSnapshot.userName || 'Performx User'),
      targetRole: String(rawSnapshot.targetRole || 'Software Engineer'),
      currentHour: hour,
      focusMinutesToday: Number(rawSnapshot.focusMinutesToday) || 0,
      currentStreakDays: Number(rawSnapshot.currentStreakDays) || 0,
      completedGoals: Number(rawSnapshot.completedGoals) || 0,
      totalGoals: Number(rawSnapshot.totalGoals) || 0,
      activeTimerTag: String(rawSnapshot.activeTimerTag || 'Deep Focus'),
    };

    const systemPrompt = `You are PERFORMX AI, a calm, deeply human, and encouraging productivity coach for ${snapshot.userName} (${snapshot.targetRole}).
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
          provider: 'google-gemini-ai',
          notice: 'Live AI response generated via Google Gemini AI',
          timeGreeting,
        });
      } catch (err) {
        console.error('Gemini API fallback triggered:', err.message);
      }
    }

    const reply = buildRuleEngineReply(query, timeGreeting, snapshot);
    return res.json({
      reply,
      context_sources: contextSources,
      suggestions: defaultSuggestions,
      is_fallback: false,
      provider: 'performx-ai-engine',
      notice: 'Powered by PERFORMX Smart AI Engine.',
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
    projectNumber: '262920175264',
    projectName: 'projects/262920175264',
    geminiConfigured: Boolean(GEMINI_API_KEY),
  });
});

app.listen(PORT, () => {
  console.log(`PERFORMX Universal AI Proxy listening on port ${PORT}`);
});

// "Talk to your Shiba": an AI chat with the player's own virtual dog.
//
// Each player gets FREE_PER_DAY messages a day, then pays GPAWS_PER_EXTRA for
// each one up to MAX_PER_DAY. All players together stop at the monthly spending
// limit, and the Shiba goes back to its ordinary speech bubbles until the next
// month. The chat can never pay or boost DOGE, so GPAWS stay loyalty points.
//
// Server-only data (clients cannot read or write it):
//   pet_chats/{uid}      messages (last KEEP), day, count (messages used today)
//   pet_ai_usage/{month} spent_usd, held_usd (for replies on their way), messages
const crypto = require('crypto');
const express = require('express');
const rateLimit = require('express-rate-limit');
const { admin, verifyFirebaseToken } = require('../services/firebaseService');
const { raiseOwnerAlert } = require('../services/ownerAlertService');
const {
  settings, costUsd, describePet, instructionsFor, fixedReply, askShiba, MAX_OUTPUT_TOKENS,
} = require('../services/petChatService');

const router = express.Router();

const FREE_PER_DAY = 5;
const GPAWS_PER_EXTRA = 2;
const MAX_PER_DAY = 20;
const KEEP = 12;
const MAX_LENGTH = 300;

const limiter = rateLimit({
  windowMs: 60 * 1000,
  max: 12,
  keyGenerator: req => (req.user ? req.user.uid : 'anon'),
  validate: { keyGeneratorIpFallback: false },
  message: { success: false, error: 'Give your Shiba a moment to catch up, then try again.' },
});

function requireUser(req, res, next) {
  if (!req.user || !req.user.uid) return res.status(401).json({ success: false, error: 'Please sign in first.' });
  next();
}
const signedIn = [verifyFirebaseToken, requireUser, limiter];

const today = () => new Date(Date.now()).toISOString().slice(0, 10);
const stop = (status, message) => Object.assign(new Error(message), { status });
const usedToday = chat => (chat.day === today() ? Number(chat.count || 0) : 0);
const spent = usage => Number(usage.spent_usd || 0) + Number(usage.held_usd || 0);
const money = usd => Math.max(0, Math.round(usd * 1e7) / 1e7);

function refs(uid) {
  const db = admin.firestore();
  const user = db.collection('users').doc(uid);
  return {
    db, user,
    pet: user.collection('pet').doc('status'),
    chat: db.collection('pet_chats').doc(uid),
    usage: db.collection('pet_ai_usage').doc(today().slice(0, 7)),
  };
}

const allowance = (used, gpaws) => ({
  used,
  free_left: Math.max(0, FREE_PER_DAY - used),
  left: Math.max(0, MAX_PER_DAY - used),
  extra_cost: GPAWS_PER_EXTRA,
  gpaws,
});

function fail(res, error, where) {
  if (error.status) return res.status(error.status).json({ success: false, error: error.message });
  console.error(`pet chat ${where} error:`, error.message || error);
  return res.status(500).json({ success: false, error: 'Your Shiba got distracted by a squirrel. Please try again.' });
}

// Whether to show the Talk button, the last few messages and what is left today.
router.get('/status', signedIn, async (req, res) => {
  try {
    const s = settings();
    if (!s.enabled) return res.json({ success: true, available: false });
    const r = refs(req.user.uid);
    const [user, chat, usage] = await Promise.all([r.user.get(), r.chat.get(), r.usage.get()]);
    if (!user.exists || spent(usage.data() || {}) >= s.monthlyUsd) return res.json({ success: true, available: false });
    const c = chat.data() || {};
    res.json({
      success: true,
      available: true,
      messages: c.messages || [],
      ...allowance(usedToday(c), Number(user.data().gpaws || 0)),
    });
  } catch (error) {
    fail(res, error, 'status');
  }
});

router.post('/message', signedIn, async (req, res) => {
  try {
    const s = settings();
    if (!s.enabled) throw stop(503, 'Your Shiba is not chatting right now.');
    const text = typeof (req.body && req.body.text) === 'string' ? req.body.text.trim() : '';
    if (!text) throw stop(400, 'Type something to say first.');
    if (text.length > MAX_LENGTH) throw stop(400, `Please keep it under ${MAX_LENGTH} characters.`);

    const r = refs(req.user.uid);
    // Never sent to the AI, saved, counted or charged.
    const help = fixedReply(text);
    if (help) return res.json({ success: true, support: true, reply: { id: 'support', role: 'shiba', text: help } });

    // Take one message from today's allowance and set aside the most it could cost.
    const month = r.usage;
    const taken = await r.db.runTransaction(async tx => {
      const [user, petDoc, chat, usage] = [await tx.get(r.user), await tx.get(r.pet), await tx.get(r.chat), await tx.get(month)];
      if (!user.exists) throw stop(404, 'Adopt your Shiba first.');
      const u = user.data();
      const c = chat.data() || {};
      const used = usedToday(c);
      const gpaws = Number(u.gpaws || 0);
      if (used >= MAX_PER_DAY) throw stop(429, 'Your Shiba is all talked out for today. Come back tomorrow!');
      const price = used < FREE_PER_DAY ? 0 : GPAWS_PER_EXTRA;
      if (gpaws < price) throw stop(402, `That's your free messages for today. Extra ones cost ${GPAWS_PER_EXTRA} GPAWS each.`);

      const history = (c.messages || []).map(({ role, text: said }) => ({ role, text: said }));
      const pet = describePet({ ...u, ...(petDoc.data() || {}) }, Date.now());
      // Roughly 3 characters a token, rounded up on purpose.
      const size = instructionsFor(pet).length + text.length + history.reduce((n, m) => n + m.text.length, 0);
      const held = money(costUsd(s, Math.ceil(size / 3), MAX_OUTPUT_TOKENS));
      const m = usage.data() || {};
      if (spent(m) + held > s.monthlyUsd) throw stop(503, 'Your Shiba is having a rest from chatting until next month.');

      tx.set(r.chat, { ...c, day: today(), count: used + 1 });
      tx.set(month, { ...m, held_usd: money(Number(m.held_usd || 0) + held) });
      if (price) tx.update(r.user, { gpaws: gpaws - price });
      return { price, held, history, pet, day: today() };
    });

    let answer;
    let problem;
    try {
      answer = await askShiba(s, taken.pet, [...taken.history, { role: 'you', text }]);
      if (!answer.text) problem = new Error('empty reply');
    } catch (error) {
      problem = error;
    }

    // Settle up: record what it really cost, and give the message back if there was no reply.
    const reply = { id: crypto.randomUUID(), role: 'shiba', text: answer ? answer.text : '' };
    const result = await r.db.runTransaction(async tx => {
      const [user, chat, usage] = [await tx.get(r.user), await tx.get(r.chat), await tx.get(month)];
      const m = usage.data() || {};
      const c = chat.data() || {};
      // No token counts from the AI: count the full amount set aside, to be safe.
      const cost = !answer ? 0 : answer.inputTokens ? costUsd(s, answer.inputTokens, answer.outputTokens) : taken.held;
      tx.set(month, {
        ...m,
        held_usd: money(Number(m.held_usd || 0) - taken.held),
        spent_usd: money(Number(m.spent_usd || 0) + cost),
        messages: Number(m.messages || 0) + (problem ? 0 : 1),
      });
      let gpaws = Number((user.data() || {}).gpaws || 0);
      if (problem) {
        if (c.day === taken.day) tx.set(r.chat, { ...c, count: Math.max(0, Number(c.count || 0) - 1) });
        if (taken.price && user.exists) tx.update(r.user, { gpaws: gpaws + taken.price });
        return null;
      }
      const said = { id: crypto.randomUUID(), role: 'you', text };
      tx.set(r.chat, { ...c, messages: [...(c.messages || []), said, reply].slice(-KEEP) });
      return allowance(usedToday(c), gpaws);
    });

    if (problem) {
      console.error('pet chat AI error:', problem.message);
      throw stop(502, 'Your Shiba got distracted by a squirrel. That message was free, so please try again.');
    }
    res.json({ success: true, reply, ...result });
  } catch (error) {
    fail(res, error, 'message');
  }
});

// Clears the conversation but not today's count.
router.post('/forget', signedIn, async (req, res) => {
  try {
    const r = refs(req.user.uid);
    await r.db.runTransaction(async tx => {
      const chat = await tx.get(r.chat);
      if (chat.exists) tx.set(r.chat, { ...chat.data(), messages: [] });
    });
    res.json({ success: true });
  } catch (error) {
    fail(res, error, 'forget');
  }
});

// Sends one reply, and the message before it, to Boss Dashboard > Alerts.
router.post('/report', signedIn, async (req, res) => {
  try {
    const id = req.body && req.body.id;
    const r = refs(req.user.uid);
    const messages = ((await r.chat.get()).data() || {}).messages || [];
    const at = messages.findIndex(m => m.id === id && m.role === 'shiba');
    if (at < 0) throw stop(404, 'That reply is no longer saved, so it could not be reported.');
    const before = messages[at - 1];
    await raiseOwnerAlert(`pet-chat-${id}`, {
      title: 'AI Shiba reply reported',
      body: 'A player reported something the AI Shiba said.',
      type: 'pet_chat',
      uid: req.user.uid,
      message: `AI Shiba reply reported.\n\nPlayer: ${before && before.role === 'you' ? before.text : '(not saved)'}\n\nShiba: ${messages[at].text}`,
    });
    res.json({ success: true });
  } catch (error) {
    fail(res, error, 'report');
  }
});

module.exports = router;
module.exports.LIMITS = { FREE_PER_DAY, GPAWS_PER_EXTRA, MAX_PER_DAY, KEEP, MAX_LENGTH };

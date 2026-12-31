// GPAWS: Golden Paw loyalty points.
//
// A partly hidden golden paw appears now and then while a signed-in player
// uses the app; tapping it collects one GPAW. In the Android app, players can
// also choose to watch an advert for GPAWS_PER_AD.
//
// They are loyalty points only. Google bans rewarding adverts with money or
// crypto, so GPAWS must never turn into DOGE or USDT, be sent to another
// player, or buy anything that pays or boosts DOGE (the current balls, collars
// and tricks all do). Players can spend them on extra messages to their Shiba
// (petChatRoutes.js).
//
// The server decides when a paw may appear and checks every collection:
//   - at most MAX_PER_HOUR paws are handed out in any rolling hour
//   - paws are spaced a random MIN_GAP_MS..MAX_GAP_MS apart
//   - one paw at a time, visible for VISIBLE_MS
//   - a paw must be the one handed out, unexpired, uncollected, and not
//     collected faster than MIN_REACTION_MS (bots)
//
// User fields (server-owned; clients cannot write them):
//   gpaws (balance), gpaws_lifetime, gpaws_recent (spawn times, ms),
//   gpaws_next_at (ms), gpaws_active {id, created_ms, expires_ms},
//   gpaws_ads {day, count} (rewarded adverts watched today, UTC)

const crypto = require('crypto');
const express = require('express');
const rateLimit = require('express-rate-limit');
const { admin, verifyFirebaseToken } = require('../services/firebaseService');
const { verifyCallback, isRewardedAdUnit } = require('../services/admobRewardService');

const router = express.Router();

const HOUR_MS = 60 * 60 * 1000;
const MAX_PER_HOUR = 5;
const MIN_GAP_MS = 6 * 60 * 1000;
const MAX_GAP_MS = 15 * 60 * 1000;
const VISIBLE_MS = 90 * 1000;
const MIN_REACTION_MS = 1000;
const GPAWS_PER_AD = 5;
const MAX_ADS_PER_DAY = 5;

const limiter = rateLimit({
  windowMs: 60 * 1000,
  max: 20,
  keyGenerator: req => (req.user ? req.user.uid : 'anon'),
  validate: { keyGeneratorIpFallback: false },
  message: { success: false, error: 'Too many requests.' },
});

function requireUser(req, res, next) {
  if (!req.user || !req.user.uid) return res.status(401).json({ success: false, error: 'Please sign in first.' });
  next();
}

const randomGap = () => MIN_GAP_MS + Math.floor(Math.random() * (MAX_GAP_MS - MIN_GAP_MS));

// Asks for a paw. Returns {paw: {id, expires_ms}} when one may appear now,
// otherwise {paw: null, retry_ms} saying when to ask again.
router.post('/spawn', verifyFirebaseToken, requireUser, limiter, async (req, res) => {
  try {
    const db = admin.firestore();
    const userRef = db.collection('users').doc(req.user.uid);
    const result = await db.runTransaction(async tx => {
      const snap = await tx.get(userRef);
      const d = snap.exists ? snap.data() : {};
      const now = Date.now();
      const active = d.gpaws_active;
      if (active && active.expires_ms > now) {
        return { paw: { id: active.id, expires_ms: active.expires_ms }, balance: Number(d.gpaws || 0) };
      }
      const recent = (Array.isArray(d.gpaws_recent) ? d.gpaws_recent : []).filter(t => now - t < HOUR_MS);
      let waitUntil = Number(d.gpaws_next_at || 0);
      if (recent.length >= MAX_PER_HOUR) waitUntil = Math.max(waitUntil, Math.min(...recent) + HOUR_MS);
      if (waitUntil > now) {
        return { paw: null, retry_ms: waitUntil - now, balance: Number(d.gpaws || 0) };
      }
      const paw = { id: crypto.randomUUID(), created_ms: now, expires_ms: now + VISIBLE_MS };
      const updates = {
        gpaws_active: paw,
        gpaws_recent: [...recent, now],
        gpaws_next_at: now + randomGap(),
      };
      if (snap.exists) tx.update(userRef, updates);
      else tx.set(userRef, updates);
      return { paw: { id: paw.id, expires_ms: paw.expires_ms }, balance: Number(d.gpaws || 0) };
    });
    res.json({ success: true, ...result });
  } catch (error) {
    console.error('gpaws spawn error:', error.message || error);
    res.status(500).json({ success: false, error: 'Could not check for GPAWS.' });
  }
});

// Collects the paw that was handed out.
router.post('/collect', verifyFirebaseToken, requireUser, limiter, async (req, res) => {
  try {
    const id = req.body && req.body.id;
    if (typeof id !== 'string' || id.length > 64) {
      return res.status(400).json({ success: false, error: 'Invalid paw.' });
    }
    const db = admin.firestore();
    const userRef = db.collection('users').doc(req.user.uid);
    const balance = await db.runTransaction(async tx => {
      const snap = await tx.get(userRef);
      const d = snap.exists ? snap.data() : {};
      const active = d.gpaws_active;
      const now = Date.now();
      if (!active || active.id !== id) {
        const err = new Error('That paw has gone. Keep an eye out for the next one!');
        err.status = 410;
        throw err;
      }
      if (now > active.expires_ms) {
        const err = new Error('Too slow! That paw has wandered off.');
        err.status = 410;
        throw err;
      }
      if (now - active.created_ms < MIN_REACTION_MS) {
        const err = new Error('Not so fast!');
        err.status = 429;
        throw err;
      }
      const newBalance = Number(d.gpaws || 0) + 1;
      tx.update(userRef, {
        gpaws: newBalance,
        gpaws_lifetime: Number(d.gpaws_lifetime || 0) + 1,
        gpaws_active: admin.firestore.FieldValue.delete(),
      });
      return newBalance;
    });
    res.json({ success: true, gpaws: balance });
  } catch (error) {
    if (error.status) return res.status(error.status).json({ success: false, error: error.message });
    console.error('gpaws collect error:', error.message || error);
    res.status(500).json({ success: false, error: 'Could not collect the paw.' });
  }
});

const today = () => new Date(Date.now()).toISOString().slice(0, 10);
const adsWatchedToday = d => (d.gpaws_ads && d.gpaws_ads.day === today() ? Number(d.gpaws_ads.count || 0) : 0);

// How many rewarded adverts this player can still watch today. The app checks
// this before offering one.
router.get('/ad-status', verifyFirebaseToken, requireUser, limiter, async (req, res) => {
  try {
    const snap = await admin.firestore().collection('users').doc(req.user.uid).get();
    const watched = snap.exists ? adsWatchedToday(snap.data()) : 0;
    res.json({
      success: true,
      reward: GPAWS_PER_AD,
      remaining: snap.exists ? Math.max(0, MAX_ADS_PER_DAY - watched) : 0,
    });
  } catch (error) {
    console.error('gpaws ad status error:', error.message || error);
    res.status(500).json({ success: false, error: 'Could not check for adverts.' });
  }
});

// Google calls this when a player has finished a rewarded advert. Every advert
// Google confirms is paid, even over the daily limit: a promised reward must
// always be given, and the limit is applied before an advert is offered.
router.get('/ad-reward', async (req, res) => {
  try {
    const params = await verifyCallback(req.originalUrl);
    if (!params) return res.status(403).json({ success: false, error: 'Invalid signature.' });

    // Signed by Google but not a player's reward (such as AdMob's "Verify URL"
    // test). Answer 200 so Google doesn't retry.
    const { user_id: uid, transaction_id: transactionId } = params;
    if (!isRewardedAdUnit(params.ad_unit)
      || !/^[A-Za-z0-9_-]{1,128}$/.test(uid || '')
      || !/^[A-Za-z0-9_-]{1,128}$/.test(transactionId || '')) {
      return res.json({ success: true, credited: false });
    }

    const db = admin.firestore();
    const userRef = db.collection('users').doc(uid);
    const rewardRef = db.collection('gpaws_ad_rewards').doc(transactionId);
    const credited = await db.runTransaction(async tx => {
      const reward = await tx.get(rewardRef);
      const snap = await tx.get(userRef);
      if (reward.exists || !snap.exists) return false; // already paid, or no such player
      const d = snap.data();
      tx.set(rewardRef, { uid, gpaws: GPAWS_PER_AD, created_ms: Date.now() });
      tx.update(userRef, {
        gpaws: Number(d.gpaws || 0) + GPAWS_PER_AD,
        gpaws_lifetime: Number(d.gpaws_lifetime || 0) + GPAWS_PER_AD,
        gpaws_ads: { day: today(), count: adsWatchedToday(d) + 1 },
      });
      return true;
    });
    res.json({ success: true, credited });
  } catch (error) {
    // Google tries again after an error.
    console.error('gpaws ad reward error:', error.message || error);
    res.status(500).json({ success: false, error: 'Could not add GPAWS.' });
  }
});

module.exports = router;
module.exports.MAX_PER_HOUR = MAX_PER_HOUR;

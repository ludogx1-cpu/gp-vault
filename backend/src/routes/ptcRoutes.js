const express = require('express');
const rateLimit = require('express-rate-limit');
const { admin, verifyFirebaseToken, isAdmin: checkIsAdmin } = require('../services/firebaseService');
const { verifyCaptchaToken, normalizeHttpUrl } = require('../utils/helpers');
const { calculateShopBonusPercent } = require('../utils/petMechanics');
const { logTransaction } = require('../services/ledgerService');
const { logRewardEvent } = require('../utils/rewardAudit');
const { syncUserBalances } = require('../utils/dataConnectSync');

const router = express.Router();

const ptcLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 20,
  message: { success: false, error: 'Too many PTC requests, please try again shortly.' },
});

router.post('/buy-ptc', ptcLimiter, verifyFirebaseToken, async (req, res) => {
  try {
    if (!req.user) {
      return res.status(401).json({ success: false, error: 'Authentication required for PTC purchase' });
    }

    const { target_url, tier, clicks, title } = req.body;
    if (!target_url || !tier || !clicks) {
      return res.status(400).json({ success: false, error: 'Missing required PTC fields' });
    }

    const safeTargetUrl = normalizeHttpUrl(target_url);
    if (!safeTargetUrl) {
      return res.status(400).json({ success: false, error: 'Target URL must be a valid http or https link' });
    }

    const { getPtcConfig } = require('../utils/helpers');
    const ptcConfig = getPtcConfig(tier, clicks);
    if (!ptcConfig) {
      return res.status(400).json({ success: false, error: 'Invalid PTC tier or clicks configuration' });
    }

    const cost = ptcConfig.totalCost;
    const userRef = admin.firestore().collection('users').doc(req.user.uid);
    const newAdRef = admin.firestore().collection('ptc_ads').doc();

    const txResult = await admin.firestore().runTransaction(async (transaction) => {
      const userSnapshot = await transaction.get(userRef);
      if (!userSnapshot.exists) throw new Error('User not found');

      const userData = userSnapshot.data() || {};
      const currentBalance = Number(userData.doge_balance || 0);

      if (currentBalance < cost) {
        throw new Error(`Insufficient balance. This ad costs ${cost} DOGE`);
      }

      const updates = {
        doge_balance: currentBalance - cost
      };
      transaction.update(userRef, updates);

      logTransaction(transaction, req.user.uid, -cost, 'create_ad', { ad_tier: tier, clicks });

      transaction.set(newAdRef, {
        target_url: safeTargetUrl,
        title: typeof title === 'string' && title.trim() ? title.trim().slice(0, 120) : "Sponsored Website",
        tier: tier,
        duration: ptcConfig.duration,
        reward: ptcConfig.reward,
        clicks_total: clicks,
        clicks_remaining: clicks,
        creator_uid: req.user.uid,
        status: 'active',
        created_at: admin.firestore.FieldValue.serverTimestamp()
      });
      return { data: userData, updates };
    });

    if (txResult && txResult.data) {
      syncUserBalances(req.user.uid, txResult.data, txResult.updates).catch(console.error);
    }

    console.log('Buy PTC request successful:', { user: req.user.uid, target_url: safeTargetUrl, tier, clicks, cost });
    res.json({ success: true, message: 'PTC ad added to the pool successfully' });
  } catch (error) {
    console.error('buy-ptc error:', error.message || error);
    res.status(400).json({ success: false, error: error.message || 'Failed to process PTC purchase' });
  }
});

router.post('/claim-ptc', ptcLimiter, verifyFirebaseToken, async (req, res) => {
  try {
    if (!req.user) {
      return res.status(401).json({ success: false, error: 'Authentication required for PTC claim' });
    }

    const { captcha_token, captcha_provider, ad_id } = req.body;

    if (!(await checkIsAdmin(req.user.uid))) {
      if (!captcha_token || !captcha_provider || !ad_id) {
        return res.status(400).json({ success: false, error: 'Missing required validation data' });
      }
      const isCaptchaValid = await verifyCaptchaToken(captcha_token, captcha_provider);
      if (!isCaptchaValid) {
        return res.status(400).json({ success: false, error: 'Invalid captcha token' });
      }
    } else if (!ad_id) {
      return res.status(400).json({ success: false, error: 'Missing ad_id' });
    }

    const userRef = admin.firestore().collection('users').doc(req.user.uid);
    const petRef = userRef.collection('pet').doc('status');
    const adRef = admin.firestore().collection('ptc_ads').doc(ad_id);
    const cooldownMs = 24 * 60 * 60 * 1000;
    const now = admin.firestore.Timestamp.now();
    let finalRewardAmount = 0;

    const txResult = await admin.firestore().runTransaction(async (transaction) => {
      const userSnapshot = await transaction.get(userRef);
      const petSnapshot = await transaction.get(petRef);
      const adSnapshot = await transaction.get(adRef);

      if (!userSnapshot.exists) {
        throw new Error('User not found in database');
      }
      if (!adSnapshot.exists) {
        throw new Error('Ad not found in database (ID: ' + ad_id + ')');
      }

      const userData = { ...(userSnapshot.data() || {}), ...(petSnapshot.data() || {}) };
      const adData = adSnapshot.data() || {};

      const remainingClicks = Number(adData.clicks_remaining || 0);

      if (!(await checkIsAdmin(req.user.uid))) {
        if (remainingClicks <= 0) {
          throw new Error('This ad has run out of clicks.');
        }
      }

      const ptcHistory = userData.ptc_history || {};
      const lastClicked = ptcHistory[ad_id];
      if (lastClicked && Date.now() - lastClicked.toDate().getTime() < cooldownMs) {
        throw new Error('Cooldown active. You can view this ad again tomorrow.');
      }

      const baseRewardAmount = Number(adData.reward || 0.0005);
      const shopBonusPercent = calculateShopBonusPercent(userData);
      finalRewardAmount = baseRewardAmount * (1 + (shopBonusPercent / 100));

      const { getStreakUpdates } = require('../utils/helpers');
      const streakUpdates = getStreakUpdates(userData);

      let history = userData.reward_history || [];
      history.unshift({ sector: 'PTC Ads', amount: finalRewardAmount, timestamp: Date.now() });
      if (history.length > 15) history = history.slice(0, 15);

      const updates = {
        doge_balance: Number(userData.doge_balance || 0) + finalRewardAmount,
        [`ptc_history.${ad_id}`]: now,
        reward_history: history,
        total_earned: admin.firestore.FieldValue.increment(finalRewardAmount),
        total_ptc_clicks: admin.firestore.FieldValue.increment(1),
        ...streakUpdates
      };
      transaction.update(userRef, updates);

      if (!(await checkIsAdmin(req.user.uid))) {
        transaction.update(adRef, {
          clicks_remaining: remainingClicks - 1
        });
      }

      logTransaction(transaction, req.user.uid, finalRewardAmount, 'ptc_reward', { ad_id });
      return { data: userData, updates };
    });

    if (txResult && txResult.data) {
      syncUserBalances(req.user.uid, txResult.data, txResult.updates).catch(console.error);
    }

    await logRewardEvent(req.user.uid, 'ptc_reward', finalRewardAmount, { ad_id });

    console.log('Claim PTC request successful for user:', req.user.uid);
    res.json({ success: true, message: 'PTC claim processed successfully' });
  } catch (error) {
    console.error('claim-ptc error:', error.message || error);
    res.status(500).json({ success: false, error: error.message || 'Failed to process PTC claim' });
  }
});

module.exports = router;

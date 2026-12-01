// Stripe webhook: unlocks "Golden Paw Ad-Free" after a confirmed payment.
//
// Setup (Render environment variables):
//   STRIPE_WEBHOOK_SECRET           whsec_... from Stripe > Developers > Webhooks
//                                   (endpoint: https://<backend>/stripe/webhook,
//                                   event: checkout.session.completed)
//   STRIPE_ADFREE_PAYMENT_LINK_ID   plink_... of the £2.99 Ad-Free Payment Link
//
// The app opens the Payment Link with ?client_reference_id=<Firebase uid>, so the
// completed Checkout Session tells us whose account to unlock. Ad-Free only hides
// ads; it never touches balances or rewards.
const express = require('express');
const crypto = require('crypto');
const { admin } = require('../services/firebaseService');

const router = express.Router();
const SIGNATURE_TOLERANCE_SECONDS = 300;
const UID_PATTERN = /^[A-Za-z0-9_-]{1,128}$/;

function verifyStripeSignature(rawBody, header, secret, nowSeconds = Math.floor(Date.now() / 1000)) {
  if (!header || !secret) return false;
  let timestamp = null;
  const signatures = [];
  for (const part of String(header).split(',')) {
    const [key, value] = part.split('=');
    if (key === 't') timestamp = Number(value);
    if (key === 'v1' && value) signatures.push(value);
  }
  if (!Number.isFinite(timestamp) || signatures.length === 0) return false;
  if (Math.abs(nowSeconds - timestamp) > SIGNATURE_TOLERANCE_SECONDS) return false;
  const expected = crypto.createHmac('sha256', secret).update(`${timestamp}.${rawBody}`, 'utf8').digest('hex');
  const expectedBuf = Buffer.from(expected, 'hex');
  return signatures.some((sig) => {
    const sigBuf = Buffer.from(sig, 'hex');
    return sigBuf.length === expectedBuf.length && crypto.timingSafeEqual(sigBuf, expectedBuf);
  });
}

async function unlockAdFree(session) {
  const linkId = process.env.STRIPE_ADFREE_PAYMENT_LINK_ID;
  if (!linkId || session.payment_link !== linkId) return 'ignored: not the Ad-Free link';
  if (session.payment_status !== 'paid') return 'ignored: not paid yet';

  const db = admin.firestore();
  const uid = session.client_reference_id;
  if (!uid || !UID_PATTERN.test(uid)) {
    await db.collection('stripe_unmatched').doc(session.id).set({
      reason: 'missing_or_invalid_uid',
      sessionId: session.id,
      email: session.customer_details?.email || null,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    return 'unmatched: no uid';
  }

  const userRef = db.collection('users').doc(uid);
  const snap = await userRef.get();
  if (!snap.exists) {
    await db.collection('stripe_unmatched').doc(session.id).set({
      reason: 'user_not_found',
      uid,
      sessionId: session.id,
      email: session.customer_details?.email || null,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    return 'unmatched: no user';
  }
  if (snap.data().adFree === true) return 'already ad-free';

  await userRef.update({
    adFree: true,
    adFreeSince: admin.firestore.FieldValue.serverTimestamp(),
    adFreeStripeSession: session.id,
  });
  return 'unlocked';
}

router.post('/webhook', express.raw({ type: '*/*', limit: '1mb' }), async (req, res) => {
  const secret = process.env.STRIPE_WEBHOOK_SECRET;
  if (!secret) return res.status(503).json({ error: 'Stripe webhook not configured' });

  const rawBody = Buffer.isBuffer(req.body) ? req.body.toString('utf8') : '';
  if (!verifyStripeSignature(rawBody, req.get('stripe-signature'), secret)) {
    return res.status(400).json({ error: 'Invalid signature' });
  }

  let event;
  try {
    event = JSON.parse(rawBody);
  } catch (e) {
    return res.status(400).json({ error: 'Invalid JSON' });
  }

  try {
    let result = 'ignored: event type';
    if (event.type === 'checkout.session.completed' || event.type === 'checkout.session.async_payment_succeeded') {
      result = await unlockAdFree(event.data?.object || {});
    }
    console.log(`Stripe webhook ${event.id} (${event.type}): ${result}`);
    return res.status(200).json({ received: true });
  } catch (error) {
    console.error('Stripe webhook failed:', error.message);
    return res.status(500).json({ error: 'Webhook handler failed' }); // Stripe retries
  }
});

module.exports = router;
module.exports.verifyStripeSignature = verifyStripeSignature;

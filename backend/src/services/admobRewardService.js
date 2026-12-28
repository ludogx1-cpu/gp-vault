// Checks AdMob's "server-side verification" callbacks for rewarded ads.
//
// When a player finishes a rewarded ad, Google calls our server with the
// player's id and a signature. Only a correctly signed call earns GPAWS, so
// nobody can claim a reward without watching an ad.
// https://developers.google.com/admob/android/ssv

const crypto = require('crypto');
const axios = require('axios');

const KEYS_URL = 'https://www.gstatic.com/admob/reward/verifier-keys.json';
const KEY_CACHE_MS = 24 * 60 * 60 * 1000; // Google allows 24 hours at most.
const KEY_RETRY_MS = 60 * 1000;

// AdMob ad unit "Golden Paw Rewarded" (ca-app-pub-2047805482197197/8664230015).
const REWARDED_AD_UNIT = '8664230015';

let cache = { keys: new Map(), fetchedAt: 0 };

async function publicKey(keyId) {
  const age = Date.now() - cache.fetchedAt;
  // Refresh when stale, or when Google has started using a new key.
  if (age > KEY_CACHE_MS || (!cache.keys.has(keyId) && age > KEY_RETRY_MS)) {
    const response = await axios.get(KEYS_URL, { timeout: 8000 });
    cache = {
      keys: new Map((response.data.keys || []).map(k => [String(k.keyId), k.pem])),
      fetchedAt: Date.now(),
    };
  }
  return cache.keys.get(keyId);
}

// Returns the callback's parameters when Google signed them, otherwise null.
// `originalUrl` must be the untouched request URL: the signature covers the
// raw query string up to "&signature=".
async function verifyCallback(originalUrl) {
  const start = originalUrl.indexOf('?');
  if (start === -1) return null;
  const query = originalUrl.slice(start + 1);
  const end = query.indexOf('&signature=');
  if (end === -1) return null;

  const signed = query.slice(0, end);
  const tail = new URLSearchParams(query.slice(end + 1));
  const signature = tail.get('signature');
  const keyId = tail.get('key_id');
  if (!signature || !/^\d{1,20}$/.test(keyId || '')) return null;

  const pem = await publicKey(keyId);
  if (!pem) return null;
  let valid = false;
  try {
    valid = crypto.verify('sha256', Buffer.from(signed), pem, Buffer.from(signature, 'base64url'));
  } catch {
    return null;
  }
  // Only signed parameters are returned.
  return valid ? Object.fromEntries(new URLSearchParams(signed)) : null;
}

const isRewardedAdUnit = adUnit => String(adUnit || '').split('/').pop() === REWARDED_AD_UNIT;

function resetKeyCache() {
  cache = { keys: new Map(), fetchedAt: 0 };
}

module.exports = { verifyCallback, isRewardedAdUnit, resetKeyCache, REWARDED_AD_UNIT };

jest.mock('../src/services/firebaseService', () => ({
  admin: { firestore: jest.fn() },
  verifyFirebaseToken: (req, res, next) => {
    req.user = req.headers['x-test-uid'] ? { uid: req.headers['x-test-uid'] } : null;
    next();
  },
}));
jest.mock('../src/utils/dataConnectSync', () => ({
  syncUserBalances: jest.fn().mockResolvedValue(),
  syncPetStats: jest.fn().mockResolvedValue(),
}));
jest.mock('axios', () => ({ get: jest.fn() }));

const crypto = require('crypto');
const axios = require('axios');
const express = require('express');
const request = require('supertest');
const { memoryFirestore, FieldValue } = require('./helpers/memoryFirestore');
const { admin } = require('../src/services/firebaseService');
const { resetKeyCache, REWARDED_AD_UNIT } = require('../src/services/admobRewardService');
const gpawsRoutes = require('../src/routes/gpawsRoutes');
const { petBuyBall, petFetch, GPAWS_BALL_PRICES } = require('../src/services/petInventoryService');

const app = express();
app.use('/gpaws', gpawsRoutes);

const google = crypto.generateKeyPairSync('ec', { namedCurve: 'prime256v1' });
const stranger = crypto.generateKeyPairSync('ec', { namedCurve: 'prime256v1' });

function callback(params = {}, { key = google.privateKey, keyId = '123' } = {}) {
  const signed = new URLSearchParams({
    ad_network: '5450213213286189855', ad_unit: REWARDED_AD_UNIT, reward_amount: '5', reward_item: 'GPAWS',
    timestamp: '1800000000000', transaction_id: 'abc123', user_id: 'luna', ...params,
  }).toString();
  const signature = crypto.sign('sha256', Buffer.from(signed), key).toString('base64url');
  return `/gpaws/ad-reward?${signed}&signature=${signature}&key_id=${keyId}`;
}

let db;
const player = (uid = 'luna') => db.rows.get(`users/${uid}`);
beforeEach(() => {
  db = memoryFirestore();
  admin.firestore.mockReturnValue(db);
  admin.firestore.FieldValue = FieldValue;
  resetKeyCache();
  axios.get.mockReset().mockResolvedValue({
    data: { keys: [{ keyId: 123, pem: google.publicKey.export({ type: 'spki', format: 'pem' }) }] },
  });
  db.rows.set('users/luna', { gpaws: 2, gpaws_lifetime: 9, doge_balance: 1 });
  jest.spyOn(console, 'error').mockImplementation(() => {});
});
afterEach(() => jest.restoreAllMocks());

describe('rewarded adverts', () => {
  test('an advert confirmed by Google pays 5 GPAWS, once, and no DOGE', async () => {
    const url = callback();
    expect((await request(app).get(url)).body).toEqual({ success: true, credited: true });
    expect(player()).toMatchObject({ gpaws: 7, gpaws_lifetime: 14, doge_balance: 1, gpaws_ads: { count: 1 } });
    const again = await request(app).get(url);
    expect(again.status).toBe(200);
    expect(again.body.credited).toBe(false);
    expect(player().gpaws).toBe(7);
  });

  test('forged or altered calls earn nothing', async () => {
    const good = callback();
    for (const url of [
      callback({}, { key: stranger.privateKey }),
      callback({}, { keyId: '999' }),
      good.replace('user_id=luna', 'user_id=rex'),
      good.replace('transaction_id=abc123', 'transaction_id=abc124'),
      good.replace(/signature=[^&]+/, 'signature=nope'),
      '/gpaws/ad-reward?user_id=luna',
      '/gpaws/ad-reward',
    ]) {
      expect((await request(app).get(url)).status).toBe(403);
    }
    expect(player().gpaws).toBe(2);
  });

  test("the user id comes from the signed part, not from anything added after it", async () => {
    db.rows.set('users/rex', { gpaws: 0 });
    await request(app).get(`${callback()}&user_id=rex&transaction_id=zzz`);
    expect(player('rex').gpaws).toBe(0);
    expect(player().gpaws).toBe(7);
  });

  test("AdMob's test call, other ad units and unknown players get a 200 but no GPAWS", async () => {
    for (const params of [{ ad_unit: '1234567890' }, { user_id: 'nobody' }, { user_id: '' }, { user_id: 'a/b' }]) {
      const res = await request(app).get(callback(params));
      expect(res.status).toBe(200);
      expect(res.body.credited).toBe(false);
    }
    expect(player().gpaws).toBe(2);
    expect(db.rows.has('users/nobody')).toBe(false);
  });

  test('Google is asked to try again if its keys or our database are unavailable', async () => {
    axios.get.mockRejectedValueOnce(new Error('offline'));
    expect((await request(app).get(callback())).status).toBe(500);
    db.failCommit = true;
    expect((await request(app).get(callback())).status).toBe(500);
    db.failCommit = false;
    expect((await request(app).get(callback())).body.credited).toBe(true);
    expect(player().gpaws).toBe(7);
  });

  test('five adverts a day are offered, then it resets the next day', async () => {
    let now = Date.UTC(2027, 0, 5, 12);
    jest.spyOn(Date, 'now').mockImplementation(() => now);
    const status = () => request(app).get('/gpaws/ad-status').set('x-test-uid', 'luna');
    expect((await request(app).get('/gpaws/ad-status')).status).toBe(401);
    expect((await status()).body).toMatchObject({ reward: 5, remaining: 5 });
    for (let i = 0; i < 5; i++) await request(app).get(callback({ transaction_id: `t${i}` }));
    expect((await status()).body.remaining).toBe(0);
    now += 24 * 60 * 60 * 1000;
    expect((await status()).body.remaining).toBe(5);
  });
});

describe('GPAWS balls', () => {
  const buy = body => petBuyBall({ user: { uid: 'luna' }, body });

  test('are bought with GPAWS only', async () => {
    db.rows.set('users/luna', { gpaws: 30, doge_balance: 500, ads_balance: 500 });
    await buy({ color: 'gold', currency: 'gpaws' });
    expect(player()).toMatchObject({ gpaws: 5, doge_balance: 500, ads_balance: 500 });
    expect(db.rows.get('users/luna/pet/status')).toMatchObject({ pet_owned_balls: ['white', 'gold'], pet_equipped_ball: 'gold' });
    await expect(buy({ color: 'gold', currency: 'gpaws' })).rejects.toThrow('already own');
    await expect(buy({ color: 'pink', currency: 'gpaws' })).rejects.toThrow('You need 50 GPAWS');
    await expect(buy({ color: 'pink', currency: 'doge' })).rejects.toThrow('Invalid currency');
    await expect(buy({ color: 'pink', currency: 'usdt' })).rejects.toThrow('Invalid currency');
  });

  test('GPAWS cannot buy a ball that pays DOGE', async () => {
    db.rows.set('users/luna', { gpaws: 100000 });
    for (const color of ['red', 'orange', 'yellow', 'green', 'blue', 'indigo', 'violet']) {
      await expect(buy({ color, currency: 'gpaws' })).rejects.toThrow('Invalid currency');
    }
    await expect(buy({ color: 'constructor', currency: 'gpaws' })).rejects.toThrow('Invalid ball color');
  });

  test('never pay DOGE when playing fetch', async () => {
    for (const color of Object.keys(GPAWS_BALL_PRICES)) {
      db.rows.set('users/luna', { doge_balance: 1 });
      db.rows.set('users/luna/pet/status', { pet_equipped_ball: color, pet_energy: 100, pet_xp: 0 });
      await petFetch({ user: { uid: 'luna' } });
      expect(player().doge_balance).toBe(1);
      expect(db.rows.get('users/luna/pet/status').pet_xp).toBe(1);
    }
  });
});

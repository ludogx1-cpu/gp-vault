jest.mock('../src/services/firebaseService', () => ({
  admin: { firestore: jest.fn(), messaging: jest.fn() },
  isAdmin: jest.fn(async (uid) => uid === 'boss'),
  verifyFirebaseToken: (req, res, next) => {
    req.user = req.headers['x-test-uid'] ? { uid: req.headers['x-test-uid'] } : null;
    next();
  },
}));
jest.mock('../src/services/faucetPayService', () => ({ faucetPaySend: jest.fn() }));
jest.mock('../src/utils/dataConnectSync', () => ({ syncUserBalances: jest.fn().mockResolvedValue() }));

const express = require('express');
const request = require('supertest');
const { memoryFirestore, FieldValue } = require('./helpers/memoryFirestore');
const { admin } = require('../src/services/firebaseService');
const { faucetPaySend } = require('../src/services/faucetPayService');
const { withdraw } = require('../src/services/withdrawalService');

const START = Date.parse('2026-12-28T12:00:00Z');
const HOUR = 60 * 60 * 1000;
const user = { uid: 'u1', email_verified: true, email: 'player@example.com' };
let db;
let push;
const player = () => db.rows.get('users/u1');
const alerts = () => [...db.rows.entries()].filter(([key]) => key.startsWith('admin_alerts/')).map(([, row]) => row);
const at = (ms) => jest.setSystemTime(START + ms);

beforeEach(() => {
  jest.useFakeTimers({ doNotFake: ['nextTick', 'setImmediate', 'setTimeout', 'setInterval', 'queueMicrotask'] });
  at(0);
  process.env.WITHDRAWAL_DAILY_LIMIT_DOGE = '3';
  db = memoryFirestore();
  admin.firestore.mockReturnValue(db);
  admin.firestore.FieldValue = FieldValue;
  admin.firestore.Timestamp = { now: () => { const t = Date.now(); return { toDate: () => new Date(t) }; } };
  push = jest.fn().mockResolvedValue({ successCount: 1 });
  admin.messaging.mockReturnValue({ sendEachForMulticast: push });
  faucetPaySend.mockReset().mockResolvedValue({ status: 200 });
  db.rows.set('users/u1', { doge_balance: 50 });
  db.rows.set('users/boss', { role: 'admin', fcm_token: 'boss-phone' });
  jest.spyOn(console, 'error').mockImplementation(() => {});
});
afterEach(() => {
  delete process.env.WITHDRAWAL_DAILY_LIMIT_DOGE;
  jest.useRealTimers();
  jest.restoreAllMocks();
});

test('exactly the limit is paid without an alert', async () => {
  await withdraw(user, 'address', 3);
  expect(faucetPaySend).toHaveBeenCalledTimes(1);
  expect(alerts()).toHaveLength(0);
});

test('one withdrawal over the limit is not paid and leaves the balance alone', async () => {
  await expect(withdraw(user, 'address', 3.5)).rejects.toThrow('support@goldenpaw.dog');
  expect(faucetPaySend).not.toHaveBeenCalled();
  expect(player()).toEqual({ doge_balance: 50 });
});

test('the player is not told what the limit is', async () => {
  const error = await withdraw(user, 'address', 40).catch((e) => e);
  expect(error.message).not.toMatch(/\d|limit/i);
});

test('several small withdrawals cannot get past the limit', async () => {
  await withdraw(user, 'address', 2);
  at(2 * HOUR);
  await expect(withdraw(user, 'address', 1.5)).rejects.toThrow('cannot be sent automatically');
  await withdraw(user, 'address', 1);
  expect(player().doge_balance).toBe(47);
});

test('the allowance comes back 24 hours after each withdrawal', async () => {
  await withdraw(user, 'address', 3);
  at(23.9 * HOUR);
  await expect(withdraw(user, 'address', 1)).rejects.toThrow('cannot be sent automatically');
  at(24.1 * HOUR);
  await withdraw(user, 'address', 3);
  expect(player().doge_balance).toBe(44);
});

test('a refunded withdrawal does not use up the allowance', async () => {
  faucetPaySend.mockRejectedValueOnce(Object.assign(new Error('Rejected'), { paymentDefinitelyNotSent: true }));
  await expect(withdraw(user, 'address', 3)).rejects.toThrow('refunded');
  at(HOUR);
  await withdraw(user, 'address', 3);
  expect(player().doge_balance).toBe(47);
});

test('the owner gets a phone notification and a saved alert', async () => {
  await expect(withdraw(user, 'address', 25)).rejects.toThrow();
  expect(alerts()).toEqual([expect.objectContaining({
    type: 'withdrawal_over_limit', uid: 'u1', email: 'player@example.com', amount: 25, address: 'address', acknowledged: false,
  })]);
  expect(push).toHaveBeenCalledTimes(1);
  expect(push.mock.calls[0][0]).toMatchObject({ tokens: ['boss-phone'] });
  expect(push.mock.calls[0][0].notification.body).toContain('25 DOGE');
});

test('repeated tries on the same day update one alert instead of flooding the owner', async () => {
  await expect(withdraw(user, 'address', 25)).rejects.toThrow();
  await expect(withdraw(user, 'address', 30)).rejects.toThrow();
  expect(alerts()).toEqual([expect.objectContaining({ amount: 30, attempts: 2 })]);
  expect(push).toHaveBeenCalledTimes(1);
});

test('a failed notification still blocks the payment and keeps the alert', async () => {
  push.mockRejectedValue(new Error('messaging down'));
  await expect(withdraw(user, 'address', 25)).rejects.toThrow('cannot be sent automatically');
  expect(alerts()).toHaveLength(1);
});

test('asking for more than the balance is an ordinary error, not an alert', async () => {
  await expect(withdraw(user, 'address', 60)).rejects.toThrow('Insufficient balance');
  expect(alerts()).toHaveLength(0);
});

test('with no limit set, withdrawals work as before', async () => {
  delete process.env.WITHDRAWAL_DAILY_LIMIT_DOGE;
  await withdraw(user, 'address', 40);
  expect(player().doge_balance).toBe(10);
});

test('a limit typed with its unit still counts', async () => {
  process.env.WITHDRAWAL_DAILY_LIMIT_DOGE = '3 DOGE';
  await expect(withdraw(user, 'address', 4)).rejects.toThrow('cannot be sent automatically');
});

describe('alerts in the Boss Dashboard', () => {
  const app = express();
  app.use(express.json());
  app.use('/admin', require('../src/routes/adminRoutes'));

  test('only the admin can read or close alerts', async () => {
    db.rows.set('admin_alerts/a1', { message: 'x', acknowledged: false });
    expect((await request(app).get('/admin/alerts').set('x-test-uid', 'u1')).status).toBe(403);
    expect((await request(app).get('/admin/alerts')).status).toBe(401);
    expect((await request(app).post('/admin/alerts/a1/done').set('x-test-uid', 'u1')).status).toBe(403);
    expect(db.rows.get('admin_alerts/a1').acknowledged).toBe(false);
  });

  test('the admin sees open alerts and can mark one as done', async () => {
    await expect(withdraw(user, 'address', 25)).rejects.toThrow();
    const open = await request(app).get('/admin/alerts').set('x-test-uid', 'boss');
    expect(open.body.alerts).toHaveLength(1);
    expect(open.body.alerts[0].message).toContain('player@example.com');
    const id = encodeURIComponent(open.body.alerts[0].id);
    expect((await request(app).post(`/admin/alerts/${id}/done`).set('x-test-uid', 'boss')).status).toBe(200);
    expect((await request(app).get('/admin/alerts').set('x-test-uid', 'boss')).body.alerts).toHaveLength(0);
  });
});

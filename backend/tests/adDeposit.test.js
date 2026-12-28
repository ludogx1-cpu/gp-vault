jest.mock('../src/services/firebaseService', () => ({ admin: { firestore: jest.fn(), messaging: jest.fn() } }));
jest.mock('../src/utils/dataConnectSync', () => ({ syncUserBalances: jest.fn().mockResolvedValue() }));
jest.mock('axios', () => ({ get: jest.fn() }));

const axios = require('axios');
const { memoryFirestore, FieldValue } = require('./helpers/memoryFirestore');
const { admin } = require('../src/services/firebaseService');
const { syncUserBalances } = require('../src/utils/dataConnectSync');
const { processAdDeposit } = require('../src/services/adDepositService');

const TOKEN = 'a1b2c3d4e5f6a7b8c9d0';
const TX = 'ed3649c51977f58562faa6986bb86a5432d93ed5';
let db;
let push;

function payment(overrides = {}) {
  return {
    valid: true, transaction_id: TX, merchant_username: 'ludogx1', payer_username: 'buyer',
    amount1: '5.00000000', currency1: 'USDT', amount2: '5.00000000', currency2: 'USDT', custom: 'u1',
    ...overrides,
  };
}
const balance = (uid = 'u1') => db.rows.get(`users/${uid}`).ads_balance;
const deposit = () => db.rows.get(`ad_deposits/${TX}`);

beforeEach(() => {
  db = memoryFirestore();
  admin.firestore.mockReturnValue(db);
  admin.firestore.FieldValue = FieldValue;
  axios.get.mockReset().mockResolvedValue({ data: payment() });
  syncUserBalances.mockClear();
  push = jest.fn().mockResolvedValue({ successCount: 1 });
  admin.messaging.mockReturnValue({ sendEachForMulticast: push });
  db.rows.set('users/boss', { role: 'admin', fcm_token: 'boss-phone' });
  db.rows.set('users/u1', { ads_balance: 1.5, doge_balance: 9 });
  jest.spyOn(console, 'error').mockImplementation(() => {});
  jest.spyOn(console, 'warn').mockImplementation(() => {});
});
afterEach(() => jest.restoreAllMocks());

test('a verified USDT payment is added to the Ad Balance and nothing else', async () => {
  const result = await processAdDeposit({ token: TOKEN });
  expect(result.status).toBe('credited');
  expect(db.rows.get('users/u1')).toEqual({ ads_balance: 6.5, doge_balance: 9 });
  expect(db.rows.get(`transactions/ad_deposit_${TX}`)).toMatchObject({ uid: 'u1', amount: 5, type: 'ad_deposit' });
  expect(axios.get.mock.calls[0][0]).toBe(`https://faucetpay.io/merchant/get-payment/${TOKEN}`);
  expect(syncUserBalances).toHaveBeenCalledTimes(1);
});

test('uses the amount FaucetPay confirms, never the amount in the callback', async () => {
  await processAdDeposit({ token: TOKEN, amount1: '5000', custom: 'u2', transaction_id: 'fake' });
  expect(balance()).toBe(6.5);
});

test('repeated and simultaneous callbacks credit the payment once', async () => {
  await Promise.all([processAdDeposit({ token: TOKEN }), processAdDeposit({ token: TOKEN })]);
  const again = await processAdDeposit({ token: TOKEN, transaction_id: TX });
  expect(again.status).toBe('already_credited');
  expect(balance()).toBe(6.5);
});

test('a payment FaucetPay does not recognise is rejected', async () => {
  axios.get.mockResolvedValue({ data: { valid: false } });
  await expect(processAdDeposit({ token: TOKEN })).rejects.toMatchObject({ statusCode: 400 });
  expect(balance()).toBe(1.5);
});

test('a payment made to a different merchant is rejected', async () => {
  axios.get.mockResolvedValue({ data: payment({ merchant_username: 'someone_else' }) });
  await expect(processAdDeposit({ token: TOKEN })).rejects.toMatchObject({ statusCode: 400 });
  expect(balance()).toBe(1.5);
});

test.each([undefined, '', '../../api/v1/balance', 'a b', { a: 1 }])('a malformed token (%p) never reaches FaucetPay', async (token) => {
  await expect(processAdDeposit({ token })).rejects.toMatchObject({ statusCode: 400 });
  expect(axios.get).not.toHaveBeenCalled();
});

test('a FaucetPay outage asks for a retry and credits nothing', async () => {
  axios.get.mockRejectedValue(new Error('timeout'));
  await expect(processAdDeposit({ token: TOKEN })).rejects.toMatchObject({ statusCode: 502 });
  expect(balance()).toBe(1.5);
});

test.each([
  ['another currency', { currency1: 'DOGE' }],
  ['an unknown user', { custom: 'nobody' }],
  ['an unusable user id', { custom: 'users/u1' }],
  ['a zero amount', { amount1: '0' }],
])('a real payment with %s is kept for manual review, not credited', async (_, overrides) => {
  axios.get.mockResolvedValue({ data: payment(overrides) });
  const result = await processAdDeposit({ token: TOKEN });
  expect(result.status).toBe('needs_review');
  expect(deposit()).toMatchObject({ status: 'needs_review', amount1: overrides.amount1 || '5.00000000' });
  expect([...db.rows.keys()].filter((key) => key.startsWith('admin_alerts/'))).toHaveLength(1);
  expect(push).toHaveBeenCalledTimes(1);
  await processAdDeposit({ token: TOKEN });
  expect(push).toHaveBeenCalledTimes(1);
  expect(balance()).toBe(1.5);
});

test('a database failure after verification is credited on the retry, even though the token is single-use', async () => {
  db.failCommit = true;
  await expect(processAdDeposit({ token: TOKEN, transaction_id: TX })).rejects.toThrow('interrupted');
  expect(balance()).toBe(1.5);
  db.failCommit = false;
  axios.get.mockResolvedValue({ data: { valid: false } });
  const retry = await processAdDeposit({ token: TOKEN, transaction_id: TX });
  expect(retry.status).toBe('credited');
  expect(balance()).toBe(6.5);
});

test('a stored payment cannot be replayed with a different token', async () => {
  db.failCommit = true;
  await expect(processAdDeposit({ token: TOKEN, transaction_id: TX })).rejects.toThrow('interrupted');
  db.failCommit = false;
  axios.get.mockResolvedValue({ data: { valid: false } });
  await expect(processAdDeposit({ token: 'guessedguessed', transaction_id: TX })).rejects.toMatchObject({ statusCode: 400 });
  expect(balance()).toBe(1.5);
});

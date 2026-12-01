jest.mock('../src/services/firebaseService', () => ({
  admin: { firestore: jest.fn() },
}));

const crypto = require('crypto');
const express = require('express');
const request = require('supertest');
const { memoryFirestore, FieldValue } = require('./helpers/memoryFirestore');
const { admin } = require('../src/services/firebaseService');
const stripeRoutes = require('../src/routes/stripeRoutes');

const SECRET = 'whsec_test_secret';
const LINK = 'plink_adfree_test';

const app = express();
app.use('/stripe', stripeRoutes);
app.use(express.json());

let db;
beforeEach(() => {
  db = memoryFirestore();
  admin.firestore.mockReturnValue(db);
  admin.firestore.FieldValue = FieldValue;
  process.env.STRIPE_WEBHOOK_SECRET = SECRET;
  process.env.STRIPE_ADFREE_PAYMENT_LINK_ID = LINK;
});

const sign = (body, secret = SECRET, t = Math.floor(Date.now() / 1000)) =>
  `t=${t},v1=${crypto.createHmac('sha256', secret).update(`${t}.${body}`).digest('hex')}`;

const event = (session, type = 'checkout.session.completed') => JSON.stringify({
  id: 'evt_1', type,
  data: { object: { id: 'cs_1', payment_link: LINK, payment_status: 'paid', client_reference_id: 'u1', ...session } },
});

const post = (body, sig = sign(body)) =>
  request(app).post('/stripe/webhook').set('Content-Type', 'application/json').set('Stripe-Signature', sig).send(body);

test('a paid Ad-Free checkout unlocks the player', async () => {
  db.rows.set('users/u1', { username: 'pup', vault_balance: 5 });
  const res = await post(event({}));
  expect(res.status).toBe(200);
  expect(db.rows.get('users/u1')).toMatchObject({ adFree: true, adFreeStripeSession: 'cs_1', vault_balance: 5 });
});

test('a bad signature is rejected and nothing changes', async () => {
  db.rows.set('users/u1', {});
  const body = event({});
  expect((await post(body, sign(body, 'whsec_wrong'))).status).toBe(400);
  expect((await post(body, 'garbage')).status).toBe(400);
  expect(db.rows.get('users/u1').adFree).toBeUndefined();
});

test('an old signature is rejected', async () => {
  db.rows.set('users/u1', {});
  const body = event({});
  expect((await post(body, sign(body, SECRET, Math.floor(Date.now() / 1000) - 3600))).status).toBe(400);
});

test('other payment links and unpaid sessions do not unlock', async () => {
  db.rows.set('users/u1', {});
  expect((await post(event({ payment_link: 'plink_other' }))).status).toBe(200);
  expect((await post(event({ payment_status: 'unpaid' }))).status).toBe(200);
  expect(db.rows.get('users/u1').adFree).toBeUndefined();
});

test('a payment with no matching player is recorded for follow-up', async () => {
  expect((await post(event({ client_reference_id: 'ghost' }))).status).toBe(200);
  expect(db.rows.get('stripe_unmatched/cs_1')).toMatchObject({ reason: 'user_not_found', uid: 'ghost' });
  expect((await post(event({ client_reference_id: null, id: 'cs_2' }))).status).toBe(200);
  expect(db.rows.get('stripe_unmatched/cs_2')).toMatchObject({ reason: 'missing_or_invalid_uid' });
});

test('without a webhook secret the endpoint is closed', async () => {
  delete process.env.STRIPE_WEBHOOK_SECRET;
  expect((await post(event({}))).status).toBe(503);
});

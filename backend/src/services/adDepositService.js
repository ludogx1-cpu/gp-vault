const axios = require('axios');
const crypto = require('crypto');
const { admin } = require('./firebaseService');
const { formatAmount } = require('../utils/helpers');
const { syncUserBalances } = require('../utils/dataConnectSync');
const { pushToOwner } = require('./ownerAlertService');

// USDT bought into a user's Ad Balance through FaucetPay's Merchant (Deposit) API.
//
// Anyone can post to the callback URL, so the only thing taken from the callback
// is the token. FaucetPay is then asked what was really paid. FaucetPay repeats a
// callback for up to four hours until it gets a 200, so crediting is keyed on its
// transaction ID and happens at most once.
const VERIFY_URL = 'https://faucetpay.io/merchant/get-payment/';
const MERCHANT_USERNAME = process.env.FAUCETPAY_MERCHANT_USERNAME || 'ludogx1';
const DEPOSIT_CURRENCY = 'USDT';

function depositError(message, statusCode) {
  return Object.assign(new Error(message), { statusCode });
}

const isId = (value) => typeof value === 'string' && /^[A-Za-z0-9_-]{6,128}$/.test(value);
const isUid = (value) => typeof value === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(value);
const hashToken = (token) => crypto.createHash('sha256').update(token).digest('hex');

async function askFaucetPay(token) {
  let data;
  try {
    ({ data } = await axios.get(VERIFY_URL + token, { timeout: 15000 }));
  } catch (error) {
    throw depositError(`FaucetPay could not be reached: ${error.message}`, 502);
  }
  if (!data || data.valid !== true) throw depositError('Payment not verified by FaucetPay', 400);
  if (String(data.merchant_username || '').toLowerCase() !== MERCHANT_USERNAME.toLowerCase()) {
    throw depositError('Payment was made to a different merchant', 400);
  }
  return {
    transaction_id: String(data.transaction_id || ''),
    payer_username: String(data.payer_username || ''),
    amount1: String(data.amount1 || ''), currency1: String(data.currency1 || ''),
    amount2: String(data.amount2 || ''), currency2: String(data.currency2 || ''),
    custom: String(data.custom || ''),
  };
}

// The token only works once. The verified payment is saved before crediting, so
// a retry can finish the job if the database failed in between.
async function getVerifiedPayment(token, claimedId) {
  const receipts = admin.firestore().collection('ad_deposit_receipts');
  const tokenHash = hashToken(token);
  if (isId(claimedId)) {
    const saved = await receipts.doc(claimedId).get();
    if (saved.exists && saved.data().tokenHash === tokenHash) return { id: claimedId, payment: saved.data().payment };
  }
  const payment = await askFaucetPay(token);
  const id = isId(payment.transaction_id) ? payment.transaction_id : `token_${tokenHash}`;
  await receipts.doc(id).set({
    tokenHash, payment, verifiedAt: admin.firestore.FieldValue.serverTimestamp(),
  });
  return { id, payment };
}

async function processAdDeposit(body) {
  const { token, transaction_id: claimedId } = body || {};
  if (!isId(token)) throw depositError('Missing or malformed token', 400);

  const { id, payment } = await getVerifiedPayment(token, claimedId);
  const db = admin.firestore();
  const depositRef = db.collection('ad_deposits').doc(id);
  const amount = Number(formatAmount(payment.amount1));
  let problem = null;
  if (payment.currency1.toUpperCase() !== DEPOSIT_CURRENCY) problem = `Paid in ${payment.currency1 || 'an unknown currency'}`;
  else if (!Number.isFinite(amount) || amount <= 0) problem = 'Amount is not valid';
  else if (!isUid(payment.custom)) problem = 'No usable user ID on the payment';
  else if (!isId(payment.transaction_id)) problem = 'No usable transaction ID on the payment';

  const result = await db.runTransaction(async (transaction) => {
    const existing = await transaction.get(depositRef);
    if (existing.exists) {
      return { status: existing.data().status === 'credited' ? 'already_credited' : existing.data().status };
    }
    const uid = problem ? null : payment.custom;
    const userRef = uid && db.collection('users').doc(uid);
    const user = userRef && await transaction.get(userRef);
    const reason = problem || (user.exists ? null : 'User not found');
    const timestamp = admin.firestore.FieldValue.serverTimestamp();

    if (reason) {
      // Real money arrived, so keep a record for the owner instead of dropping it.
      transaction.set(depositRef, { ...payment, status: 'needs_review', reason, timestamp });
      transaction.set(db.collection('admin_alerts').doc(`ad_deposit_${id}`), {
        type: 'ad_deposit_needs_review',
        message: `FaucetPay deposit ${id} (${payment.amount1} ${payment.currency1}) was not credited: ${reason}.`,
        timestamp, acknowledged: false,
      });
      return { status: 'needs_review', isNew: true };
    }

    const data = user.data();
    const updates = { ads_balance: Number(formatAmount(Number(data.ads_balance || 0) + amount)) };
    transaction.update(userRef, updates);
    transaction.set(depositRef, { ...payment, uid, amount, status: 'credited', timestamp });
    transaction.set(db.collection('transactions').doc(`ad_deposit_${id}`), {
      uid, amount, type: 'ad_deposit',
      metadata: { currency: DEPOSIT_CURRENCY, faucetPayTransactionId: id }, timestamp,
    });
    return { status: 'credited', uid, data, updates };
  });

  if (result.status === 'credited') {
    syncUserBalances(result.uid, result.data, result.updates).catch(console.error);
  }
  if (result.isNew) {
    await pushToOwner('Ad deposit needs checking', `A FaucetPay deposit of ${payment.amount1} ${payment.currency1} could not be added to an Ad Balance.`);
  }
  return { status: result.status, id };
}

module.exports = { processAdDeposit };

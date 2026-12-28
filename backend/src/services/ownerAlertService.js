const { admin } = require('./firebaseService');

// Alerts for the owner: saved in admin_alerts (Boss Dashboard > Alerts) and sent
// as a push notification to the phone or browser the admin last signed in on.

async function ownerTokens() {
  const users = admin.firestore().collection('users');
  const found = [];
  if (process.env.ADMIN_UID) found.push(await users.doc(process.env.ADMIN_UID).get());
  const admins = await users.where('role', '==', 'admin').limit(5).get();
  found.push(...admins.docs);
  return [...new Set(found.filter((doc) => doc.exists).map((doc) => doc.data().fcm_token).filter(Boolean))];
}

// Never throws: a missed notification must not change what happens to money.
async function pushToOwner(title, body) {
  try {
    const tokens = await ownerTokens();
    if (tokens.length === 0) {
      console.error(`Owner alert not pushed (no admin device has notifications on): ${title}`);
      return;
    }
    await admin.messaging().sendEachForMulticast({ notification: { title, body }, tokens });
  } catch (error) {
    console.error('Owner push notification failed:', error.message);
  }
}

// Saves an alert under a fixed ID. Raising the same ID again updates the saved
// alert and counts the attempt, but only the first one is pushed.
async function raiseOwnerAlert(id, { title, body, ...details }) {
  try {
    const db = admin.firestore();
    const ref = db.collection('admin_alerts').doc(id);
    const isNew = await db.runTransaction(async (transaction) => {
      const existing = await transaction.get(ref);
      const attempts = existing.exists ? Number(existing.data().attempts || 1) + 1 : 1;
      transaction.set(ref, {
        ...details, attempts, acknowledged: false,
        timestamp: admin.firestore.FieldValue.serverTimestamp(),
      });
      return !existing.exists;
    });
    if (isNew) await pushToOwner(title, body);
  } catch (error) {
    console.error(`Owner alert ${id} could not be saved:`, error.message);
    await pushToOwner(title, body);
  }
}

module.exports = { pushToOwner, raiseOwnerAlert };

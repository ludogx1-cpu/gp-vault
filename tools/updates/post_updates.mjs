// Adds the updates in content/updates.json to the "Latest updates" box on
// the site and in the app (Firestore "updates" collection). Each update has
// a fixed id, so running it again only changes text that was edited.
// Needs FIREBASE_SA (service-account JSON) in the environment.
import { readFile } from 'node:fs/promises';
import admin from 'firebase-admin';

admin.initializeApp({ credential: admin.credential.cert(JSON.parse(process.env.FIREBASE_SA)) });
const db = admin.firestore();
const updates = JSON.parse(await readFile(new URL('../../content/updates.json', import.meta.url), 'utf8'));

for (const u of updates) {
  if (!/^[a-z0-9-]{4,80}$/.test(u.id) || !u.title || !u.message || !/^\d{4}-\d{2}-\d{2}$/.test(u.date)) {
    throw new Error(`Bad update: ${JSON.stringify(u)}`);
  }
  // Midday UK time on the given date, so the newest shows first.
  const timestamp = admin.firestore.Timestamp.fromDate(new Date(`${u.date}T12:00:00Z`));
  await db.collection('updates').doc(u.id).set({ title: u.title, message: u.message, timestamp });
  console.log('Saved', u.id);
}

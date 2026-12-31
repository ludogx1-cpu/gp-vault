// Adds the updates in content/updates.json to the "Latest updates" box on
// the site and in the app (Firestore "updates" collection). Each update has
// a fixed id, so running it again only changes text that was edited.
// Needs FIREBASE_SA (service-account JSON) in the environment.
import { readFile } from 'node:fs/promises';
import admin from 'firebase-admin';

admin.initializeApp({ credential: admin.credential.cert(JSON.parse(process.env.FIREBASE_SA)) });
const db = admin.firestore();
const updates = JSON.parse(await readFile(new URL('../../content/updates.json', import.meta.url), 'utf8'));

for (const [i, u] of updates.entries()) {
  if (!/^[a-z0-9-]{4,80}$/.test(u.id) || !u.title || !u.message || !/^\d{4}-\d{2}-\d{2}$/.test(u.date)) {
    throw new Error(`Bad update: ${JSON.stringify(u)}`);
  }
  // Midday UTC on the given date, less a second per place in the file, so the
  // board keeps the file's order (newest first) when a day has several updates.
  const timestamp = admin.firestore.Timestamp.fromMillis(Date.parse(`${u.date}T12:00:00Z`) - i * 1000);
  await db.collection('updates').doc(u.id).set({ title: u.title, message: u.message, timestamp });
  console.log('Saved', u.id);
}

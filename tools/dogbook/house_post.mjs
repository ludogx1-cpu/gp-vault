// Shared by every post Golden Paw itself makes in DogBook (Zen's weekly
// challenge, tips and questions). These always show "Golden Paw" as the author,
// so nobody mistakes them for posts from players. Likes and comments start at
// zero and are only ever added by real people.
import crypto from 'node:crypto';
import { readFile, mkdir, writeFile } from 'node:fs/promises';
import sharp from 'sharp';

const PROJECT = 'golden-paw-database';
const BUCKET = `${PROJECT}.firebasestorage.app`;
export const ADMIN_UID = 'P8iffVqbUgetAVA4MdHVZ1CfvUv1'; // the admin can edit or delete them in the app

const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/'/g, '&#39;');

function wrap(text, max) {
  const lines = [];
  let line = '';
  for (const word of text.split(' ')) {
    if ((line + ' ' + word).trim().length > max) { lines.push(line); line = word; } else line = (line + ' ' + word).trim();
  }
  if (line) lines.push(line);
  return lines;
}

/** A 1080×1080 card: `text` in large type under `heading`, with Zen in the corner. */
export async function housePostCard({ heading, text, art }) {
  const shiba = await readFile(new URL(`../../assets/${art}`, import.meta.url));
  const dog = await sharp(shiba).resize(470, 470, { fit: 'inside' }).toBuffer();
  const lines = wrap(text, 22);
  const size = lines.length > 4 ? 56 : 64;
  const lineH = Math.round(size * 1.22);
  const top = 250;
  const tspans = lines.map((l, i) => `<tspan x="80" y="${top + i * lineH}">${esc(l)}</tspan>`).join('');
  const svg = `<svg width="1080" height="1080" xmlns="http://www.w3.org/2000/svg">
    <rect width="1080" height="1080" fill="#f3ede2"/>
    <rect x="40" y="40" width="1000" height="1000" rx="48" fill="none" stroke="#c99a1e" stroke-width="6"/>
    <text x="80" y="150" font-family="DejaVu Sans, Arial, sans-serif" font-size="40" font-weight="bold" fill="#b8860b">${esc(heading)}</text>
    <text font-family="DejaVu Sans, Arial, sans-serif" font-size="${size}" font-weight="bold" fill="#2b2213">${tspans}</text>
    <text x="80" y="990" font-family="DejaVu Sans, Arial, sans-serif" font-size="30" fill="#6b5a3a">DogBook · goldenpaw.dog</text>
  </svg>`;
  return sharp(Buffer.from(svg))
    .composite([{ input: dog, left: 1080 - 470 - 60, top: 1080 - 470 - 70 }])
    .jpeg({ quality: 88, mozjpeg: true })
    .toBuffer();
}

/** Saves the card to ./preview/ for a dry run. */
export async function preview(id, jpeg) {
  await mkdir('preview', { recursive: true });
  await writeFile(`preview/${id}.jpg`, jpeg);
}

/** Needs FIREBASE_SA (service-account JSON) in the environment. */
export async function openDogbook() {
  const { default: admin } = await import('firebase-admin');
  admin.initializeApp({ credential: admin.credential.cert(JSON.parse(process.env.FIREBASE_SA)), storageBucket: BUCKET });
  const db = admin.firestore();
  return { admin, db, posts: db.collection('dogbook_posts') };
}

/** Uploads a card and returns its public address. */
export async function uploadCard(admin, path, jpeg) {
  const token = crypto.randomUUID();
  await admin.storage().bucket().file(path).save(jpeg, {
    resumable: false,
    contentType: 'image/jpeg',
    metadata: { cacheControl: 'public, max-age=31536000', metadata: { firebaseStorageDownloadTokens: token } },
  });
  return `https://firebasestorage.googleapis.com/v0/b/${BUCKET}/o/${encodeURIComponent(path)}?alt=media&token=${token}`;
}

/** Posts once. Returns false, changing nothing, if `id` is already there. */
export async function publishHousePost(admin, posts, { id, jpeg, caption, extra = {} }) {
  const ref = posts.doc(id);
  if ((await ref.get()).exists) return false;
  const path = `dogbook/${id}.jpg`;
  const url = await uploadCard(admin, path, jpeg);
  await ref.set({
    uid: ADMIN_UID,
    author_name: 'Golden Paw',
    dog_id: '',
    dog_name: 'Zen',
    dog_photo_url: '',
    caption,
    images: [{ url, path }],
    image_url: url,
    image_path: path,
    like_count: 0,
    comment_count: 0,
    share_count: 0,
    report_count: 0,
    hidden: false,
    ...extra,
    created_at: admin.firestore.FieldValue.serverTimestamp(),
  });
  return true;
}

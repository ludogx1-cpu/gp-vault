// Zen's weekly prompt for DogBook.
// Run every Monday by the "DogBook weekly prompt" workflow. It:
//   1. reports how last week's prompt went (posts and different owners), and
//   2. posts this week's prompt from Zen, the Golden Paw Shiba.
// Safe to run again in the same week: it won't post twice.
// Needs FIREBASE_SA (service-account JSON). With DRY_RUN=1 it only writes the
// picture to ./preview/ and prints the post, without touching the database.
import { ADMIN_UID, housePostCard, openDogbook, preview, publishHousePost } from './house_post.mjs';

const DRY_RUN = process.env.DRY_RUN === '1';

// One prompt a week, in this order, then round again. Short and photo-friendly.
export const PROMPTS = [
  'Show us the most ridiculous place your dog has fallen asleep.',
  "What's your dog's favourite toy? Show us how well-loved it is.",
  'Muddy paws! Share your messiest walk photo.',
  'Puppy picture vs now. Show us how much they have grown.',
  'The guilty face. Show us your dog after mischief.',
  "Best seat in the house: where does your dog always sit?",
  'Show us your dog doing their best trick.',
  'Ears up! Share your dog listening very carefully.',
  'Walk buddies: share a photo from your favourite walk.',
  'Bath time. Brave, or not so brave?',
  'Zoomies! Share a photo of your dog mid-run.',
  'Snack face. Show us the look they give you at dinner time.',
];
const START = Date.UTC(2026, 10, 23); // Monday 23 November 2026: prompt 1

/** Monday (UTC) of the week containing `when`. */
export function mondayOf(when) {
  const d = new Date(Date.UTC(when.getUTCFullYear(), when.getUTCMonth(), when.getUTCDate()));
  const back = (d.getUTCDay() + 6) % 7;
  d.setUTCDate(d.getUTCDate() - back);
  return d;
}

export function promptFor(monday) {
  const weeks = Math.round((monday.getTime() - START) / (7 * 864e5));
  const n = ((weeks % PROMPTS.length) + PROMPTS.length) % PROMPTS.length;
  return { number: n + 1, text: PROMPTS[n], week: weeks + 1 };
}

export const promptCard = text => housePostCard({ heading: "ZEN'S WEEKLY CHALLENGE", text, art: 'shiba_young_adult_v2.png' });

export function captionFor(prompt) {
  return `📸 Zen's challenge this week: ${prompt.text}\n\n`
    + 'Join in by sharing your own post in DogBook, and say hello to everyone else who does. '
    + 'A new challenge arrives every Monday. 🐾';
}

async function main() {
  const monday = mondayOf(new Date());
  const prompt = promptFor(monday);
  const id = `zen-prompt-${monday.toISOString().slice(0, 10)}`;
  const caption = captionFor(prompt);
  const jpeg = await promptCard(prompt.text);

  if (DRY_RUN) {
    await preview(id, jpeg);
    console.log(`[dry run] ${id} (prompt ${prompt.number}, week ${prompt.week})\n${caption}`);
    return;
  }

  const { admin, posts, db } = await openDogbook();

  // 1. How did last week go? Posts from players (not Golden Paw) since last Monday.
  const lastMonday = new Date(monday.getTime() - 7 * 864e5);
  const weekBefore = new Date(monday.getTime() - 14 * 864e5);
  const since = async (from, to) => {
    const snap = await posts.where('created_at', '>=', from).where('created_at', '<', to).get();
    const people = new Set();
    let count = 0;
    snap.forEach(d => { const p = d.data(); if (p.uid && p.uid !== ADMIN_UID) { count++; people.add(p.uid); } });
    return { count, people };
  };
  const last = await since(lastMonday, monday);
  const before = await since(weekBefore, lastMonday);
  const returning = [...last.people].filter(u => before.people.has(u)).length;
  const report = `Last week: ${last.count} posts from ${last.people.size} owners `
    + `(${returning} also posted the week before). Week before: ${before.count} posts from ${before.people.size} owners.`;
  console.log(report);
  await db.collection('dogbook_prompt_stats').doc(lastMonday.toISOString().slice(0, 10)).set({
    week_start: lastMonday, posts: last.count, owners: last.people.size, returning_owners: returning, recorded_at: new Date(),
  }, { merge: true });
  if (process.env.GITHUB_STEP_SUMMARY) {
    const { appendFile } = await import('node:fs/promises');
    await appendFile(process.env.GITHUB_STEP_SUMMARY, `### DogBook\n${report}\n\nThis week: prompt ${prompt.number}, "${prompt.text}"\n`);
  }

  // 2. This week's prompt (once only).
  const posted = await publishHousePost(admin, posts, {
    id, jpeg, caption, extra: { prompt: true, prompt_number: prompt.number },
  });
  if (!posted) { console.log(`${id} is already posted; nothing to do.`); return; }
  console.log(`Posted ${id}: ${prompt.text}`);
}

if (import.meta.url === `file://${process.argv[1]}`) await main();

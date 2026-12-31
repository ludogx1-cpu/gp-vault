// One-off: puts the new name, DogBook, into the weekly challenges Zen posted
// while it was called The Book Of Dog (caption and picture). Only touches
// Golden Paw's own posts; likes, comments and dates stay as they are. Run by the
// "DogBook welcome post" workflow. Safe to run again.
import { ADMIN_UID, openDogbook, uploadCard } from './house_post.mjs';
import { PROMPTS, promptCard } from './weekly_prompt.mjs';

const { admin, posts } = await openDogbook();
const snap = await posts.where('prompt', '==', true).get();
for (const doc of snap.docs) {
  const p = doc.data();
  if (p.uid !== ADMIN_UID || !/book of dog/i.test(p.caption || '')) continue;
  const text = PROMPTS[p.prompt_number - 1];
  if (!text || !p.caption.includes(text)) { console.log(`Skipped ${doc.id}: its challenge is no longer in the list.`); continue; }
  const path = `dogbook/${doc.id}-v2.jpg`;
  const url = await uploadCard(admin, path, await promptCard(text));
  await doc.ref.update({
    caption: p.caption.replace(/the book of dog/gi, 'DogBook'),
    images: [{ url, path }],
    image_url: url,
    image_path: path,
  });
  if (p.image_path && p.image_path !== path) {
    await admin.storage().bucket().file(p.image_path).delete({ ignoreNotFound: true });
  }
  console.log('Renamed in', doc.id);
}

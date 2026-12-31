// Zen's midweek posts for DogBook: a dog care tip on Wednesdays and a question
// on Fridays. Run by the "DogBook midweek posts" workflow with KIND=tip or
// KIND=question. Safe to run again in the same week: it won't post twice.
// Needs FIREBASE_SA (service-account JSON). With DRY_RUN=1 it only writes the
// picture to ./preview/ and prints the post, without touching the database.
import { housePostCard, openDogbook, preview, publishHousePost } from './house_post.mjs';
import { mondayOf } from './weekly_prompt.mjs';

const GUIDE = 'goldenpaw.dog/dog-care';

// Every tip comes from the free guides in web/dog-care. If a guide changes,
// change its tip too.
export const TIPS = [
  'Let them sniff! A slow, sniffy walk tires the brain as much as a fast one tires the legs.',
  'Never use human toothpaste on a dog. Pick one made for dogs instead.',
  'Can you hear nails clicking on a hard floor? They probably need a trim.',
  'Changing food? Mix in more of the new one over 7 to 10 days.',
  'Lead gone tight? Stop and stand still. Walk on when it goes slack.',
  'Puppies can sleep 18 to 20 hours a day. Let sleeping pups lie.',
  'Grapes and raisins can harm dogs, even in small amounts.',
  'Scared of bangs? It is fine to comfort your dog. You cannot reward fear.',
  'Check ears once a week for redness, smell or lots of wax.',
  'Moved house or changed number? Update the microchip details.',
  'Keep treats to about a tenth of daily food.',
  'Rainy day? Try hide-and-seek or a scent game at home.',
];

export const QUESTIONS = [
  "What is your dog's silliest nickname?",
  'What is the strangest thing your dog has ever barked at?',
  "What is your dog's favourite word?",
  'Sofa, bed or floor: where does your dog really sleep?',
  'What does your dog do when you get home?',
  'How did your dog get their name?',
  'Walks in the rain: yes please, or no thank you?',
  'What is the cheekiest thing your dog has ever stolen?',
  "Who is your dog's best friend?",
  'What would your dog do as a job?',
  "What is your dog's favourite walk?",
  'If your dog could talk, what would they say first?',
];

const START = Date.UTC(2027, 0, 4); // week of Monday 4 January 2027: number 1

const KINDS = {
  tip: { list: TIPS, heading: "ZEN'S DOG CARE TIP", art: 'shiba_adult_v2.png' },
  question: { list: QUESTIONS, heading: 'ZEN ASKS...', art: 'shiba_puppy_v2.png' },
};

/** The post of this `kind` for the week that starts on `monday`. */
export function midweekPost(kind, monday) {
  const k = KINDS[kind];
  if (!k) throw new Error(`KIND must be tip or question, not "${kind}"`);
  const weeks = Math.round((monday.getTime() - START) / (7 * 864e5));
  const n = ((weeks % k.list.length) + k.list.length) % k.list.length;
  const text = k.list[n];
  return {
    id: `zen-${kind}-${monday.toISOString().slice(0, 10)}`,
    heading: k.heading,
    art: k.art,
    text,
    caption: kind === 'tip'
      ? `💡 Zen's tip: ${text}\n\nThere is more in our free dog care guide at ${GUIDE}. This is general information, so ask your vet about your own dog. 🐾`
      : `💬 Zen asks: ${text}\n\nTell us in the comments. Photos welcome in a post of your own! 🐾`,
  };
}

async function main() {
  const post = midweekPost(process.env.KIND, mondayOf(new Date()));
  const jpeg = await housePostCard(post);
  if (process.env.DRY_RUN === '1') {
    await preview(post.id, jpeg);
    console.log(`[dry run] ${post.id}\n${post.caption}`);
    return;
  }
  const { admin, posts } = await openDogbook();
  const posted = await publishHousePost(admin, posts, { id: post.id, jpeg, caption: post.caption });
  console.log(posted ? `Posted ${post.id}: ${post.text}` : `${post.id} is already posted; nothing to do.`);
}

if (import.meta.url === `file://${process.argv[1]}`) await main();

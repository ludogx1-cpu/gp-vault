// Which blog posts are shown, and how their text is tidied.
// Keep in step with lib/src/blog_rules.dart, which does the same inside the app.

// Old posts that no longer match how Golden Paw works (deposits into the Doge
// Bank, APY, "earn crypto" claims). They stay in Firestore but are not published.
// Their old addresses are redirected to /articles/ in firebase.json.
export const RETIRED_POST_IDS = new Set([
  '8qc4CyGgnQXEwvq75Hcr', // golden-paw-mid-month-newsletter
  'ANDmjFSnXCi61jx3spPp', // the-golden-paw-self-discipline-guide-savings-plan
  'E115wTsJfQERrQCooAtk', // golden-paw-monthly-newsletter
  'EMxq0fP4Km1jnZHQSebl', // major-update-timewall-is-officially-integrated
  'KmT3nECtKyq6AKmqBWK9', // why-the-dogeogotcha-makes-golden-paw-unique
  'Tep2m7GOoNljsMXDWdwP', // feature-update-doge-bank-wallet-is-live
  'TjS328M9QV5dYGJYNqcS', // best-crypto-faucets-2026-why-golden-paw-is-the-ultimate-choi
]);

const HEADER = /^(?:\*\*|__)?(?:meta\s+description|seo\s+title|subject|email\s+subject|preview\s+text|preheader)\s*:/i;

// Contact addresses used in older posts.
const OLD_EMAILS = /ludogx1@gmail\.com|goldenpaw\.dogeadmin@gmail\.com/gi;

// Removes leaked draft/email headers ("Meta Description: ...", "Subject: ...")
// from the first five lines of text. A title may come before them.
export function cleanPostContent(md) {
  let seen = 0;
  return String(md || '').replace(/\r\n/g, '\n').split('\n').filter((line) => {
    if (!line.trim() || seen >= 5) return true;
    seen += 1;
    return !HEADER.test(line.trim());
  }).join('\n').trim().replace(OLD_EMAILS, 'support@goldenpaw.dog');
}

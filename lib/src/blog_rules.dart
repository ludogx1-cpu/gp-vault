// Which blog posts are shown in the app, and how their text is tidied.
// Keep in step with tools/blog/post_rules.mjs, which does the same for the website.

/// Old posts and updates that no longer match how Golden Paw works (deposits
/// into the Doge Bank, APY, "earn crypto" claims). They stay in Firestore but
/// are not shown.
const Set<String> retiredPostIds = {
  '8qc4CyGgnQXEwvq75Hcr', // golden-paw-mid-month-newsletter
  'ANDmjFSnXCi61jx3spPp', // the-golden-paw-self-discipline-guide-savings-plan
  'E115wTsJfQERrQCooAtk', // golden-paw-monthly-newsletter
  'EMxq0fP4Km1jnZHQSebl', // major-update-timewall-is-officially-integrated
  'KmT3nECtKyq6AKmqBWK9', // why-the-dogeogotcha-makes-golden-paw-unique
  'Tep2m7GOoNljsMXDWdwP', // feature-update-doge-bank-wallet-is-live
  'TjS328M9QV5dYGJYNqcS', // best-crypto-faucets-2026-why-golden-paw-is-the-ultimate-choi
  // Updates board
  '4OQKu8aJOX3upOeGRvSD', // Doge Bank Wallet Launched
  'LCcJQAs2ybj7UTPvWQ1w', // The Temptation Shield (Golden Paw Bank)
  '9a2dNrkF6re7oPkrIDHP', // TimeWall Integration
  'vgR7C5bEif9BKx7Rx9Fo', // TimeWall Integration is LIVE!
  'bxVZTePE3cdQWO83KVhY', // Staking Fixes (ends with a stray drafting note)
  'cl3tLBdT9Pb3Hy4goEzk', // Bonus Sponsor link is not working (feature removed)
  'IseDeQ2cmod2NH8cXfpX', // PTC & Bonus Sponsors Fully Fixed (feature removed)
  '2GVATds7Hye6G2L8vYf8', // Untitled: old faucet reward amounts
  'lTsvesLgcgtxm0jhJPYl', // Untitled: old boop reward amount
  'J6d6CuLYi8c8h2s3nkvB', // Faucet reward "permanently" 0.004 DOGE (no longer true)
};

final RegExp _leakedHeader = RegExp(
  r'^(?:\*\*|__)?(?:meta\s+description|seo\s+title|subject|email\s+subject|preview\s+text|preheader)\s*:',
  caseSensitive: false,
);

/// Contact addresses used in older posts.
final RegExp _oldEmails = RegExp(
  r'ludogx1@gmail\.com|goldenpaw\.dogeadmin@gmail\.com',
  caseSensitive: false,
);

/// Removes leaked draft/email headers ("Meta Description: ...", "Subject: ...")
/// from the first five lines of text. A title may come before them.
String cleanBlogContent(String raw) {
  var seen = 0;
  return raw.replaceAll('\r\n', '\n').split('\n').where((line) {
    final text = line.trim();
    if (text.isEmpty || seen >= 5) return true;
    seen++;
    return !_leakedHeader.hasMatch(text);
  }).join('\n').trim().replaceAll(_oldEmails, 'support@goldenpaw.dog');
}

import test from 'node:test';
import assert from 'node:assert/strict';
import { RETIRED_POST_IDS, cleanPostContent } from './post_rules.mjs';

test('removes a leaked header at the top', () => {
  assert.equal(cleanPostContent('Subject: Come back\n\nHey everyone'), 'Hey everyone');
});
test('removes a leaked header that follows a title', () => {
  assert.equal(cleanPostContent('**A title**\n\nMeta Description: "Discover"\n\nBody'), '**A title**\n\n\nBody');
});
test('leaves the same words alone further down', () => {
  const text = 'One\nTwo\nThree\nFour\nFive\nSubject: kept';
  assert.equal(cleanPostContent(text), text);
});
test('shows the current contact address in older posts', () => {
  assert.equal(cleanPostContent('Email ludogx1@gmail.com'), 'Email support@goldenpaw.dog');
});
test('the best-faucets post is retired and the November newsletter is not', () => {
  assert.ok(RETIRED_POST_IDS.has('TjS328M9QV5dYGJYNqcS'));
  assert.ok(!RETIRED_POST_IDS.has('news-2026-11'));
});

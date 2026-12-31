import assert from 'node:assert/strict';
import { test } from 'node:test';
import { captionFor, mondayOf, promptFor } from './weekly_prompt.mjs';
import { midweekPost, QUESTIONS, TIPS } from './zen_midweek.mjs';

const week = n => new Date(Date.UTC(2027, 0, 4 + 7 * n));

test('midweek posts go through the list in order, then round again', () => {
  assert.equal(midweekPost('tip', week(0)).text, TIPS[0]);
  assert.equal(midweekPost('question', week(1)).text, QUESTIONS[1]);
  assert.equal(midweekPost('tip', week(TIPS.length)).text, TIPS[0]);
  assert.equal(midweekPost('tip', week(-1)).text, TIPS.at(-1));
});

test('a run delayed past midnight still belongs to the same week', () => {
  const sat = mondayOf(new Date(Date.UTC(2027, 0, 9, 3)));
  assert.equal(midweekPost('question', sat).id, 'zen-question-2027-01-04');
});

test('unknown kinds are refused', () => {
  assert.throws(() => midweekPost(undefined, week(0)), /KIND/);
});

test('the weekly challenge keeps its order and uses the new name', () => {
  const p = promptFor(new Date(Date.UTC(2026, 11, 28)));
  assert.equal(p.number, 6);
  assert.match(captionFor(p), /DogBook/);
});

import test from 'node:test';
import assert from 'node:assert/strict';
import {
  MAX_CLOCK_AHEAD_MS,
  clampTimestamp,
  isValidKey,
  shouldReplace,
  toWire,
  valueBytes
} from '../services/userDataSync.js';

test('only known keys are accepted', () => {
  for (const key of [
    'settings', 'favorite_exercises', 'plan_calendar', 'workout_reminders', 'step_goal',
    'hydration:2026-12-14', 'meal_template:abc-1', 'custom_split:split_9',
    'custom_exercise:x.y', 'feature:homeLayout'
  ]) assert.equal(isValidKey(key), true, key);
  for (const key of [
    '', 'settings:extra', 'hydration:', 'meal_template:a b', '$where', 'feature:../x',
    'meal_template:' + 'a'.repeat(81), null, undefined, 5
  ]) assert.equal(isValidKey(key), false, String(key));
});

test('the newest change wins, and a tie keeps what is stored', () => {
  assert.equal(shouldReplace(null, 5), true);
  assert.equal(shouldReplace({ updatedAtMs: 100 }, 101), true);
  assert.equal(shouldReplace({ updatedAtMs: 100 }, 100), false);
  assert.equal(shouldReplace({ updatedAtMs: 100 }, 99), false);
});

test('a clock set far ahead cannot win forever', () => {
  const now = 1_800_000_000_000;
  assert.equal(clampTimestamp(now - 1000, now), now - 1000);
  assert.equal(clampTimestamp(now + 10 * 24 * 3600 * 1000, now), now + MAX_CLOCK_AHEAD_MS);
  assert.equal(clampTimestamp('nope', now), now);
  assert.equal(clampTimestamp(-4, now), now);
});

test('deleted items travel as markers without their value', () => {
  assert.deepEqual(
    toWire({ key: 'meal_template:a', value: { n: 1 }, deleted: true, updatedAtMs: 7 }),
    { key: 'meal_template:a', value: null, deleted: true, updatedAt: 7 }
  );
  assert.deepEqual(
    toWire({ key: 'step_goal', value: 9000, deleted: false, updatedAtMs: 8 }),
    { key: 'step_goal', value: 9000, deleted: false, updatedAt: 8 }
  );
});

test('value size is measured in bytes', () => {
  assert.equal(valueBytes({ a: 'é' }), Buffer.byteLength('{"a":"é"}'));
  const loop = {}; loop.self = loop;
  assert.equal(valueBytes(loop), Infinity);
});

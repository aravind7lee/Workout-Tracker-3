import test from 'node:test';
import assert from 'node:assert/strict';
import { dayKey, isDayKey, streakSummary } from '../services/trainingStreak.js';

const check = key => ({ date: new Date(key), dayKey: key });

test('calendar keys honor the local offset across UTC midnight', () => {
  assert.equal(dayKey(new Date('2026-12-11T19:00:00Z'), 330), '2026-12-12');
  assert.equal(dayKey(new Date('2026-12-12T02:00:00Z'), -300), '2026-12-11');
  assert.equal(isDayKey('2026-02-31'), false);
});

test('replays preserve their original date and duplicates count only once', () => {
  const summary = streakSummary([
    check('2026-12-12'), check('2026-12-11'), check('2026-12-12'),
  ], '2026-12-12');
  assert.equal(summary.currentStreak, 2);
  assert.equal(summary.totalCheckIns, 2);
  assert.equal(summary.streakStartDate, '2026-12-11');
  assert.equal(summary.canCheckIn, false);
});

test('a missed day breaks the streak, and workouts do not auto-check in', () => {
  const previous = [check('2026-12-10'), check('2026-12-11')];
  assert.equal(streakSummary(previous, '2026-12-12').currentStreak, 2);
  assert.equal(streakSummary(previous, '2026-12-12').isActiveToday, false);
  assert.equal(streakSummary([...previous, {
    ...check('2026-12-12'), workoutId: 'workout',
  }], '2026-12-13').currentStreak, 0);
  const resumed = streakSummary([...previous, check('2026-12-13')], '2026-12-13');
  assert.equal(resumed.currentStreak, 1);
  assert.equal(resumed.longestStreak, 2);
});

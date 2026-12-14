import assert from 'node:assert/strict';
import test from 'node:test';

import { nutritionGoalForAge } from '../services/tdeeCalculator.js';

test('nutrition setup keeps minor targets at maintenance', () => {
  for (const goal of ['deficit', 'bulk', 'strength', 'maintenance', 'recomposition']) {
    assert.equal(nutritionGoalForAge(17, goal), 'maintenance');
    assert.equal(nutritionGoalForAge(18, goal), goal);
  }
});

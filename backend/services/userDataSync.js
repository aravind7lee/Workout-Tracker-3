// Rules for the per-account data store that keeps devices in step.

const FIXED_KEYS = new Set([
  'settings',
  'favorite_exercises',
  'plan_calendar',
  'workout_reminders',
  'step_goal',
  'hydration_reminders'
]);

// A key with an id after the colon holds one item of a list, so two devices can
// add different items at the same time without overwriting each other.
const ITEM_KEY = /^(meal_template|custom_split|custom_exercise|feature|hydration):[A-Za-z0-9_.\-]{1,80}$/;

export const MAX_VALUE_BYTES = 256 * 1024;
export const MAX_KEYS_PER_USER = 3000;
// A device clock this far ahead is treated as "now", so one wrong clock can't
// make its changes unbeatable.
export const MAX_CLOCK_AHEAD_MS = 5 * 60 * 1000;

export const isValidKey = (key) =>
  typeof key === 'string' && (FIXED_KEYS.has(key) || ITEM_KEY.test(key));

export const clampTimestamp = (value, now = Date.now()) => {
  const ms = Number(value);
  if (!Number.isFinite(ms) || ms <= 0) return now;
  return Math.min(Math.floor(ms), now + MAX_CLOCK_AHEAD_MS);
};

export const valueBytes = (value) => {
  try {
    return Buffer.byteLength(JSON.stringify(value ?? null), 'utf8');
  } catch {
    return Infinity;
  }
};

/** True when an incoming change should replace the stored one. */
export const shouldReplace = (stored, incomingMs) =>
  !stored || incomingMs > (stored.updatedAtMs || 0);

export const toWire = (row) => ({
  key: row.key,
  value: row.deleted ? null : row.value,
  deleted: Boolean(row.deleted),
  updatedAt: row.updatedAtMs
});

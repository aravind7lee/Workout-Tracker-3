const dayMs = 86400000;

export const dayKey = (date, offsetMinutes = 0) =>
  new Date(date.getTime() + offsetMinutes * 60000).toISOString().slice(0, 10);

export const validOffset = offset =>
  Number.isInteger(offset) && offset >= -840 && offset <= 840;

export const isDayKey = key => {
  if (typeof key !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(key)) return false;
  const date = new Date(key);
  return Number.isFinite(date.getTime()) && dayKey(date) === key;
};

export function streakSummary(history, today) {
  const byDay = new Map();
  for (const entry of history ?? []) {
    if (entry.workoutId) continue;
    const date = new Date(entry.date);
    const key = entry.dayKey || (Number.isFinite(date.getTime()) ? dayKey(date) : null);
    if (isDayKey(key)) byDay.set(key, date);
  }
  const dates = [...byDay.keys()].sort();
  let run = 0;
  let longestStreak = 0;
  let previous = -Infinity;
  let start = null;
  const streakHistory = dates.map(key => {
    const date = Date.parse(key);
    if (date - previous === dayMs) run++;
    else {
      run = 1;
      start = key;
    }
    previous = date;
    longestStreak = Math.max(longestStreak, run);
    return {
      date: byDay.get(key),
      dayKey: key,
      streakDay: run,
      tier: run <= 7 ? 'Beginner' : run <= 30 ? 'Intermediate' : run <= 100 ? 'Advanced' : 'Expert',
    };
  });
  const lastCheckInDate = dates.at(-1) ?? null;
  const isActiveToday = byDay.has(today);
  const currentStreak = previous >= Date.parse(today) - dayMs ? run : 0;
  return {
    currentStreak, longestStreak, lastCheckInDate, isActiveToday,
    totalCheckIns: dates.length, canCheckIn: !isActiveToday,
    streakStartDate: currentStreak ? start : null, streakHistory,
    checkInDates: dates,
  };
}

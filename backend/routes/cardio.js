import express from 'express';
import { createHash } from 'node:crypto';
import mongoose from 'mongoose';
import auth from '../middleware/auth.js';
import { DailyStepLog, CardioSession } from '../models/CardioActivity.js';
import { emitToUser } from '../services/realtimeGateway.js';
import { isDayKey } from '../services/trainingStreak.js';
import { notifyStepGoalReached } from '../services/notificationService.js';

const router = express.Router();
router.use(auth);

const userId = (req) => req.user._id || req.user.id;
const ALLOWED_SOURCES = new Set(['device_sensor', 'manual', 'hybrid']);
const ALLOWED_INTENSITIES = new Set(['Low', 'Moderate', 'Vigorous', 'Intervals']);
const ALLOWED_DISTANCE_SOURCES = new Set(['none', 'gps_measured', 'manual', 'step_estimate']);

const sanitizeRoutePoints = (raw) => {
  if (!Array.isArray(raw)) return [];
  const valid = [];
  for (const pt of raw) {
    if (!pt || typeof pt !== 'object') continue;
    const { lat, lng } = pt;
    if (Number.isFinite(lat) && Number.isFinite(lng) && lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180) {
      const timestamp = typeof pt.timestamp === 'string' ? new Date(pt.timestamp) : null;
      if (timestamp && !Number.isFinite(timestamp.getTime())) continue;
      const altitudeMeters = pt.altitudeMeters;
      const cumulativeMeters = pt.cumulativeMeters;
      const movingSeconds = pt.movingSeconds;
      valid.push({
        lat: Number(lat.toFixed(6)), lng: Number(lng.toFixed(6)),
        ...(pt.startsSegment === true && { startsSegment: true }),
        ...(pt.endsLap === true && { endsLap: true }),
        ...(timestamp && { timestamp }),
        ...(Number.isFinite(altitudeMeters) && Math.abs(altitudeMeters) <= 12000 && { altitudeMeters }),
        ...(Number.isFinite(cumulativeMeters) && cumulativeMeters >= 0 && cumulativeMeters <= 3500000 && { cumulativeMeters }),
        ...(Number.isFinite(movingSeconds) && movingSeconds >= 0 && movingSeconds <= 86400 && { movingSeconds }),
      });
    }
  }
  if (valid.length <= 500) return valid;
  const step = valid.length / 500;
  const sampled = [];
  for (let i = 0; i < 499; i++) {
    sampled.push(valid[Math.floor(i * step)]);
  }
  sampled.push(valid[valid.length - 1]);
  return sampled;
};

router.get('/summary', async (req, res) => {
  try {
    const uid = userId(req);
    const days = Math.min(90, Math.max(1, Number.parseInt(req.query.days, 10) || 14));
    const since = new Date();
    since.setDate(since.getDate() - days);

    const [dailySteps, sessions] = await Promise.all([
      DailyStepLog.find({ user: uid }).sort({ dateKey: -1 }).limit(days).lean(),
      CardioSession.find({ user: uid, completedAt: { $gte: since } })
        .sort({ completedAt: -1 })
        .limit(80)
        .lean()
    ]);

    const goalSteps = dailySteps.length > 0 ? dailySteps[0].goalSteps : 8000;
    res.json({
      success: true,
      dailySteps,
      sessions,
      goalSteps
    });
  } catch (error) {
    res.status(500).json({ success: false, message: 'Unable to load cardio summary', error: error.message });
  }
});

router.post('/steps', async (req, res) => {
  try {
    const uid = userId(req);
    const dateKey = String(req.body?.dateKey || '').trim();
    if (!isDayKey(dateKey)) {
      return res.status(400).json({ success: false, message: 'Valid YYYY-MM-DD dateKey is required.' });
    }

    const measuredSteps = Math.max(0, Math.min(250000, Math.round(Number(req.body?.measuredSteps) || 0)));
    const manualSteps = Math.max(0, Math.min(250000, Math.round(Number(req.body?.manualSteps) || 0)));
    const goalSteps = Math.max(1000, Math.min(100000, Math.round(Number(req.body?.goalSteps) || 8000)));
    const distanceKm = Math.max(0, Number(req.body?.distanceKm) || 0);
    const caloriesBurned = Math.max(0, Math.round(Number(req.body?.caloriesBurned) || 0));
    const activeMinutes = Math.max(0, Math.round(Number(req.body?.activeMinutes) || 0));
    const hours = req.body?.hourlyMeasuredSteps;
    const hourlyMeasuredSteps = Object.fromEntries(
      hours && typeof hours === 'object'
        ? Object.entries(hours).filter(([key, count]) =>
            /^(?:[0-9]|1[0-9]|2[0-3])$/.test(key) &&
            Number.isInteger(count) && count > 0 && count <= measuredSteps)
        : []
    );
    if (Object.values(hourlyMeasuredSteps).reduce((sum, count) => sum + count, 0) > measuredSteps) {
      return res.status(400).json({ success: false, message: 'Invalid hourly step counts.' });
    }
    const rawSource = String(req.body?.source || 'device_sensor');
    const source = ALLOWED_SOURCES.has(rawSource) ? rawSource : 'device_sensor';

    const rawObservedAt = req.body?.updatedAt ? new Date(req.body.updatedAt) : new Date();
    const observedAt = Number.isFinite(rawObservedAt.getTime())
      ? new Date(Math.min(Date.now(), rawObservedAt.getTime()))
      : new Date();
    const oldCount = { $ifNull: ['$measuredSteps', 0] };
    const latest = { $gte: [observedAt, { $ifNull: ['$observedAt', new Date(0)] }] };
    const useIncomingCount = { $or: [
      { $gt: [measuredSteps, oldCount] },
      { $and: [{ $eq: [measuredSteps, oldCount] }, latest] },
    ] };
    const identity = { user: uid, dateKey };
    const update = [{ $set: {
      measuredSteps: { $max: [measuredSteps, oldCount] },
      manualSteps: { $cond: [latest, manualSteps, { $ifNull: ['$manualSteps', 0] }] },
      goalSteps: { $cond: [latest, goalSteps, { $ifNull: ['$goalSteps', goalSteps] }] },
      distanceKm: { $cond: [useIncomingCount, distanceKm, '$distanceKm'] },
      caloriesBurned: { $cond: [useIncomingCount, caloriesBurned, '$caloriesBurned'] },
      activeMinutes: { $cond: [useIncomingCount, activeMinutes, '$activeMinutes'] },
      hourlyMeasuredSteps: { $cond: [useIncomingCount, { $literal: hourlyMeasuredSteps }, '$hourlyMeasuredSteps'] },
      source: { $cond: [useIncomingCount, source, '$source'] },
      observedAt: { $max: [observedAt, { $ifNull: ['$observedAt', new Date(0)] }] },
      createdAt: { $ifNull: ['$createdAt', '$$NOW'] },
    } }];
    let doc;
    try {
      doc = await DailyStepLog.findOneAndUpdate(identity, update, { upsert: true, new: true });
    } catch (error) {
      if (error.code !== 11000) throw error;
      doc = await DailyStepLog.findOneAndUpdate(identity, update, { new: true });
    }

    emitToUser(uid, 'cardio_updated', { type: 'steps', dateKey });
    if (doc.measuredSteps + doc.manualSteps >= doc.goalSteps) {
      void notifyStepGoalReached({ userId: uid, dateKey, goalSteps: doc.goalSteps }).catch((err) => {
        console.warn('Step goal push warning:', err.message);
      });
    }
    res.json({ success: true, stepLog: doc });
  } catch (error) {
    res.status(500).json({ success: false, message: 'Unable to save step count', error: error.message });
  }
});

router.get('/sessions', async (req, res) => {
  try {
    const uid = userId(req);
    const limit = Math.min(100, Math.max(1, Number.parseInt(req.query.limit, 10) || 40));
    const sessions = await CardioSession.find({ user: uid }).sort({ completedAt: -1 }).limit(limit);
    res.json({ success: true, sessions });
  } catch (error) {
    res.status(500).json({ success: false, message: 'Unable to load cardio sessions', error: error.message });
  }
});

router.post('/sessions', async (req, res) => {
  let recordingId;
  try {
    const uid = userId(req);
    const title = String(req.body?.title || '').trim();
    const activityType = String(req.body?.activityType || 'Running').trim();
    const seconds = Math.round(Number(req.body?.durationSeconds) || 0);
    const durationSeconds = seconds >= 1 && seconds <= 86400 ? seconds : undefined;
    const durationMinutes = durationSeconds
      ? Math.ceil(durationSeconds / 60)
      : Math.round(Number(req.body?.durationMinutes) || 0);

    if (!title || title.length > 140) {
      return res.status(400).json({ success: false, message: 'Enter a session title of up to 140 characters.' });
    }
    if (durationMinutes < 1 || durationMinutes > 1440) {
      return res.status(400).json({ success: false, message: 'Duration must be between 1 and 1440 minutes.' });
    }

    const clientLocalId = typeof req.body?.clientLocalId === 'string' && req.body.clientLocalId.trim()
      ? req.body.clientLocalId.trim()
      : null;

    if (clientLocalId?.length > 140) {
      return res.status(400).json({ success: false, message: 'Invalid recording ID.' });
    }
    if (clientLocalId) {
      recordingId = createHash('sha256').update(String(uid)).update(':').update(clientLocalId)
        .digest('hex').slice(0, 24);
      const existing = await CardioSession.findOne({ user: uid, clientLocalId });
      if (existing) {
        return res.status(200).json({ success: true, session: existing, deduplicated: true });
      }
    }

    const rawHr = req.body?.avgHeartRate;
    const parsedHr = rawHr === null || rawHr === undefined || rawHr === '' ? null : Math.round(Number(rawHr));
    const avgHeartRate = parsedHr !== null && Number.isFinite(parsedHr) && parsedHr >= 30 && parsedHr <= 250
      ? parsedHr
      : null;

    const rawIntensity = String(req.body?.intensity || 'Moderate');
    const intensity = ALLOWED_INTENSITIES.has(rawIntensity) ? rawIntensity : 'Moderate';
    const source = req.body?.source === 'measured_timer' ? 'measured_timer' : 'manual';
    const distanceKm = Number(req.body?.distanceKm ?? 0);
    const completedAt = req.body?.completedAt ? new Date(req.body.completedAt) : new Date();
    const startedAt = req.body?.startedAt ? new Date(req.body.startedAt) : undefined;
    if (!Number.isFinite(distanceKm) || distanceKm < 0 || distanceKm > 3500 ||
        !Number.isFinite(completedAt.getTime()) ||
        (startedAt && (!Number.isFinite(startedAt.getTime()) || startedAt > completedAt))) {
      return res.status(400).json({ success: false, message: 'Invalid activity distance or date.' });
    }
    const rawDistSource = String(req.body?.distanceSource || '');
    const distanceSource = ALLOWED_DISTANCE_SOURCES.has(rawDistSource)
      ? rawDistSource
      : (distanceKm > 0 ? 'manual' : 'none');
    const routePoints = sanitizeRoutePoints(req.body?.routePoints);

    const session = await CardioSession.create({
      ...(recordingId && { _id: recordingId }),
      user: uid,
      clientLocalId,
      activityType: activityType || 'Running',
      title,
      durationMinutes,
      durationSeconds,
      distanceKm,
      distanceSource,
      routePoints,
      calories: Math.max(0, Math.round(Number(req.body?.calories) || 0)),
      avgHeartRate,
      steps: Math.max(0, Math.round(Number(req.body?.steps) || 0)),
      intensity,
      source,
      notes: String(req.body?.notes || '').trim(),
      completedAt,
      startedAt
    });

    emitToUser(uid, 'cardio_updated', { type: 'session', sessionId: session._id });
    res.status(201).json({ success: true, session });
  } catch (error) {
    if (error.code === 11000 && recordingId) {
      const session = await CardioSession.findOne({ _id: recordingId, user: userId(req) }).catch(() => null);
      if (session) return res.json({ success: true, session, deduplicated: true });
    }
    console.error('Unable to save cardio session:', error.message);
    return res.status(500).json({ success: false, message: 'Unable to save cardio session' });
  }
});

router.delete('/sessions/:id', async (req, res) => {
  try {
    if (!mongoose.Types.ObjectId.isValid(req.params.id)) {
      return res.status(400).json({ success: false, message: 'Invalid cardio session ID.' });
    }
    const uid = userId(req);
    const deleted = await CardioSession.findOneAndDelete({ _id: req.params.id, user: uid });
    if (!deleted) {
      return res.status(404).json({ success: false, message: 'Cardio session not found.' });
    }
    emitToUser(uid, 'cardio_updated', { type: 'session_deleted', sessionId: req.params.id });
    res.json({ success: true, message: 'Cardio session deleted.' });
  } catch (error) {
    res.status(500).json({ success: false, message: 'Unable to delete cardio session', error: error.message });
  }
});

export default router;

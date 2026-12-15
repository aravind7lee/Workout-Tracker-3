import express from 'express';
import auth from '../middleware/auth.js';
import UserData from '../models/UserData.js';
import { emitToUser } from '../services/realtimeGateway.js';
import {
  MAX_KEYS_PER_USER,
  MAX_VALUE_BYTES,
  clampTimestamp,
  isValidKey,
  shouldReplace,
  toWire,
  valueBytes
} from '../services/userDataSync.js';

const router = express.Router();
router.use(auth);

const userId = (req) => req.user._id || req.user.id;

// GET /api/user-data?since=<ms>
// Everything this account changed after `since`, newest state of each key.
router.get('/', async (req, res) => {
  try {
    const since = Math.max(0, Number(req.query.since) || 0);
    const rows = await UserData.find({ user: userId(req), updatedAtMs: { $gt: since } })
      .sort({ updatedAtMs: 1 })
      .limit(MAX_KEYS_PER_USER)
      .lean();
    res.json({ success: true, items: rows.map(toWire), serverTime: Date.now() });
  } catch (error) {
    console.error('Error reading user data:', error.message);
    res.status(500).json({ success: false, message: 'Unable to load your synced data' });
  }
});

// PUT /api/user-data/:key  { value, updatedAt, deleted?, device? }
router.put('/:key', async (req, res) => {
  try {
    const key = String(req.params.key || '');
    if (!isValidKey(key)) {
      return res.status(400).json({ success: false, message: 'Unknown data key' });
    }
    const deleted = req.body?.deleted === true;
    const value = deleted ? null : req.body?.value;
    if (!deleted && (value === undefined || valueBytes(value) > MAX_VALUE_BYTES)) {
      return res.status(400).json({ success: false, message: 'Value is missing or too large' });
    }
    const uid = userId(req);
    const incomingMs = clampTimestamp(req.body?.updatedAt);
    const stored = await UserData.findOne({ user: uid, key }).lean();
    if (!shouldReplace(stored, incomingMs)) {
      // Another device already saved something newer. Hand it back.
      return res.json({ success: true, applied: false, item: toWire(stored) });
    }
    if (!stored && await UserData.countDocuments({ user: uid }) >= MAX_KEYS_PER_USER) {
      return res.status(409).json({ success: false, message: 'Too many synced items' });
    }
    const device = typeof req.body?.device === 'string' ? req.body.device.slice(0, 80) : '';
    const row = await UserData.findOneAndUpdate(
      { user: uid, key },
      { $set: { value, deleted, updatedAtMs: incomingMs, device } },
      { upsert: true, new: true, setDefaultsOnInsert: true }
    ).lean();
    emitToUser(uid, 'userdata_updated', { key, updatedAt: incomingMs, device });
    res.json({ success: true, applied: true, item: toWire(row) });
  } catch (error) {
    // Two devices created the same key at once. The loser retries as an update.
    if (error?.code === 11000) {
      return res.status(409).json({ success: false, message: 'Try again' });
    }
    console.error('Error saving user data:', error.message);
    res.status(500).json({ success: false, message: 'Unable to save your synced data' });
  }
});

export default router;

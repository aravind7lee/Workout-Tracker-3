import express from 'express';
import mongoose from 'mongoose';
import auth from '../middleware/auth.js';
import ChatMessage from '../models/ChatMessage.js';
import { emitToRoom, getOnlineUsersCount } from '../services/realtimeGateway.js';
import {
  BUILT_IN_CHAT_ROOMS,
  normalizeRoomName,
  saveAndBroadcastChatMessage,
  toSocketRoomName
} from '../services/chatService.js';
import { getBlockedUserIds } from '../services/moderationService.js';

const router = express.Router();
router.use(auth);

const getUserId = (req) => req.user._id || req.user.id;

router.get('/rooms', (req, res) => {
  res.json({
    success: true,
    rooms: BUILT_IN_CHAT_ROOMS,
    onlineCount: getOnlineUsersCount()
  });
});

router.get('/messages', async (req, res) => {
  try {
    const room = normalizeRoomName(req.query.room, { defaultRoom: 'general' });
    if (!room) {
      return res.status(400).json({ success: false, message: 'Valid room name is required.' });
    }

    const limit = Math.min(100, Math.max(1, Number.parseInt(req.query.limit, 10) || 50));
    const blockedIds = await getBlockedUserIds({ viewerId: getUserId(req) });
    const query = { room };
    if (blockedIds.length > 0) {
      query.sender = { $nin: blockedIds };
    }

    if (req.query.before !== undefined && req.query.before !== '') {
      if (typeof req.query.before !== 'string') {
        return res.status(400).json({ success: false, message: 'Invalid before cursor.' });
      }
      const beforeCursor = req.query.before.trim();
      if (/^[a-f\d]{24}$/i.test(beforeCursor) && mongoose.Types.ObjectId.isValid(beforeCursor)) {
        query._id = { $lt: new mongoose.Types.ObjectId(beforeCursor) };
      } else {
        const beforeDate = /^\d+$/.test(beforeCursor)
          ? new Date(Number(beforeCursor))
          : new Date(beforeCursor);
        if (Number.isNaN(beforeDate.getTime())) {
          return res.status(400).json({ success: false, message: 'Invalid before cursor.' });
        }
        query.createdAt = { $lt: beforeDate };
      }
    }

    const rows = await ChatMessage.find(query)
      .sort({ createdAt: -1, _id: -1 })
      .limit(limit + 1)
      .populate('sender', 'name profileImage');

    const hasMore = rows.length > limit;
    const messages = (hasMore ? rows.slice(0, limit) : rows).reverse();

    res.json({ success: true, room, messages, hasMore });
  } catch (error) {
    res.status(500).json({ success: false, message: 'Unable to load chat messages', error: error.message });
  }
});

router.post('/messages', async (req, res) => {
  try {
    const { message, deduplicated } = await saveAndBroadcastChatMessage({
      senderId: getUserId(req),
      room: req.body?.room,
      message: req.body?.message,
      messageType: req.body?.messageType,
      attachment: req.body?.attachment,
      clientMessageId: req.body?.clientMessageId,
      senderName: req.body?.senderName
    });

    res.status(deduplicated ? 200 : 201).json({
      success: true,
      data: message,
      deduplicated
    });
  } catch (error) {
    const status = error.statusCode || 500;
    res.status(status).json({
      success: false,
      message: status >= 500 ? 'Unable to send chat message' : error.message,
      ...(status >= 500 ? { error: error.message } : {})
    });
  }
});

router.delete('/messages/:id', async (req, res) => {
  try {
    if (!mongoose.Types.ObjectId.isValid(req.params.id)) {
      return res.status(400).json({ success: false, message: 'Invalid message ID.' });
    }

    const existing = await ChatMessage.findById(req.params.id);
    if (!existing) {
      return res.status(404).json({ success: false, message: 'Message not found.' });
    }
    if (String(existing.sender) !== String(getUserId(req))) {
      return res.status(403).json({ success: false, message: 'You can only delete your own messages.' });
    }

    await existing.deleteOne();
    emitToRoom(toSocketRoomName(existing.room), 'chat:deleted', {
      room: existing.room,
      messageId: existing._id,
      _id: existing._id
    });

    res.json({
      success: true,
      message: 'Message deleted.',
      messageId: existing._id,
      room: existing.room
    });
  } catch (error) {
    res.status(500).json({ success: false, message: 'Unable to delete chat message', error: error.message });
  }
});

export default router;

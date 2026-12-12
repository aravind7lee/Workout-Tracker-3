import express from 'express';
import mongoose from 'mongoose';
import auth from '../middleware/auth.js';
import User from '../models/User.js';
import ChatMessage, { chatRetentionCutoff } from '../models/ChatMessage.js';
import { getOnlineUsersCount } from '../services/realtimeGateway.js';
import {
  BUILT_IN_CHAT_ROOMS,
  authorizeChatRoom,
  emitChatEvent,
  normalizeRoomName,
  saveAndBroadcastChatMessage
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

router.get('/users', async (req, res) => {
  try {
    const viewer = getUserId(req);
    const blocked = await getBlockedUserIds({ viewerId: viewer });
    const cursor = req.query.after;
    const search = req.query.q;
    if ((cursor !== undefined && (typeof cursor !== 'string' || !/^[a-f0-9]{24}$/.test(cursor))) ||
        (search !== undefined && (typeof search !== 'string' || search.length > 80))) {
      return res.status(400).json({ success: false, message: 'Invalid directory filter.' });
    }
    const query = { _id: { $nin: [viewer, ...blocked] }, blockedUsers: { $ne: viewer } };
    if (cursor) query._id.$gt = cursor;
    if (search?.trim()) {
      const escaped = Array.from(search.trim(), (char) =>
        '\\^$.*+?()[]{}|'.includes(char) ? '\\' + char : char
      ).join('');
      query.name = { $regex: escaped, $options: 'i' };
    }
    const users = await User.find(query).select('name').sort({ _id: 1 }).limit(51).lean();
    const page = users.slice(0, 50);
    res.json({ success: true, users: page, next: users.length > 50 ? page.at(-1)._id : null });
  } catch (error) {
    console.error('Chat directory failed', error.message);
    res.status(500).json({ success: false, message: 'Unable to load users.' });
  }
});

// Private conversations the viewer is part of, newest first, with the last
// message and the timestamps of recent incoming messages for unread counts.
router.get('/conversations', async (req, res) => {
  try {
    const viewer = String(getUserId(req));
    if (!/^[a-f0-9]{24}$/.test(viewer)) return res.json({ success: true, conversations: [] });
    const blocked = (await getBlockedUserIds({ viewerId: viewer })).map(String);
    const rows = await ChatMessage.aggregate([
      {
        $match: {
          room: { $regex: `^dm:([a-f0-9]{24}:)?${viewer}(:[a-f0-9]{24})?$` },
          createdAt: { $gt: chatRetentionCutoff() }
        }
      },
      { $sort: { createdAt: -1 } },
      {
        $group: {
          _id: '$room',
          last: { $first: '$$ROOT' },
          incoming: {
            $push: { $cond: [{ $ne: [{ $toString: '$sender' }, viewer] }, '$createdAt', '$$REMOVE'] }
          }
        }
      },
      { $sort: { 'last.createdAt': -1 } },
      { $limit: 100 }
    ]);
    const peerIds = rows.map((r) => r._id.split(':').slice(1).find((id) => id !== viewer)).filter(Boolean);
    const peers = await User.find({ _id: { $in: peerIds } }).select('name').lean();
    const names = new Map(peers.map((p) => [String(p._id), p.name]));
    const conversations = rows
      .map((r) => {
        const peerId = r._id.split(':').slice(1).find((id) => id !== viewer);
        return {
          room: r._id,
          peerId,
          peerName: names.get(peerId) || 'GRIND-X Athlete',
          lastMessage: {
            message: r.last.message,
            messageType: r.last.messageType,
            sender: String(r.last.sender),
            createdAt: r.last.createdAt
          },
          incoming: r.incoming.slice(0, 99).map((d) => new Date(d).getTime())
        };
      })
      .filter((c) => c.peerId && !blocked.includes(c.peerId));
    res.json({ success: true, conversations });
  } catch (error) {
    console.error('Chat conversations failed', error.message);
    res.status(500).json({ success: false, message: 'Unable to load conversations.' });
  }
});

router.get('/messages', async (req, res) => {
  try {
    const room = normalizeRoomName(req.query.room, { defaultRoom: 'general' });
    if (!room) {
      return res.status(400).json({ success: false, message: 'Valid room name is required.' });
    }

    authorizeChatRoom(room, getUserId(req));
    const limit = Math.min(100, Math.max(1, Number.parseInt(req.query.limit, 10) || 50));
    const blockedIds = await getBlockedUserIds({ viewerId: getUserId(req) });
    const query = { room, createdAt: { $gt: chatRetentionCutoff() } };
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
        query.createdAt.$lt = beforeDate;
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
    if (error.statusCode) return res.status(error.statusCode).json({ success: false, message: error.message });
    console.error('Chat history failed', error.message);
    res.status(500).json({ success: false, message: 'Unable to load chat messages.' });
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
    if (status >= 500) console.error('Chat delivery failed', error.message);
    res.status(status).json({
      success: false,
      message: status >= 500 ? 'Unable to send chat message.' : error.message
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
    emitChatEvent(existing.room, 'chat:deleted', {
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

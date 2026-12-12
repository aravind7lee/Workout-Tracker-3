import { createHash } from 'node:crypto';
import ChatMessage, { chatRetentionCutoff } from '../models/ChatMessage.js';
import User from '../models/User.js';
import { emitToRoom, emitToUser } from './realtimeGateway.js';
import { containsObjectionableContent } from './moderationService.js';
import { sendSocialNotification } from './notificationService.js';

export const BUILT_IN_CHAT_ROOMS = [
  { id: 'general', name: 'General', description: 'Daily training talk & community check-ins' },
  { id: 'prs', name: 'PRs & Wins', description: 'Celebrate personal records & milestones' },
  { id: 'nutrition', name: 'Nutrition', description: 'Macros, meal prep & hydration tips' },
  { id: 'form-check', name: 'Form Check', description: 'Technique cues & lifting feedback' }
];

const ALLOWED_MESSAGE_TYPES = new Set(['text', 'workout', 'pr']);
const MAX_ROOM_LENGTH = 100;
const MAX_MESSAGE_LENGTH = 1500;

/**
 * Convert a logical chat room ID into its Socket.IO room key.
 */
export const toSocketRoomName = (room) => `chat:${room}`;

/**
 * Validate and normalize a chat room name. Returns null when invalid.
 */
export const normalizeRoomName = (rawRoom, { defaultRoom = null } = {}) => {
  if (rawRoom === undefined || rawRoom === null || rawRoom === '') {
    return defaultRoom;
  }
  if (typeof rawRoom !== 'string') return null;
  const trimmed = rawRoom.trim();
  if (!trimmed || trimmed.length > MAX_ROOM_LENGTH || /[\r\n\0]/.test(trimmed)) {
    return null;
  }
  return trimmed;
};

const directRoomPattern = /^dm:([a-f0-9]{24}):([a-f0-9]{24})$/;
const directRoomPrefix = /^dm:/i;
export const isDirectRoom = (room) => directRoomPrefix.test(room);

export function authorizeChatRoom(room, userId) {
  if (!isDirectRoom(room)) return [];
  const match = directRoomPattern.exec(room);
  if (!match || match[1] >= match[2] || !match.slice(1).includes(String(userId))) {
    throw createValidationError('This conversation is private.', 403);
  }
  return match.slice(1);
}

export function emitChatEvent(room, event, payload) {
  if (isDirectRoom(room)) {
    const participants = directRoomPattern.exec(room)?.slice(1) || [];
    for (const participant of participants) emitToUser(participant, event, payload);
  } else {
    emitToRoom(toSocketRoomName(room), event, payload);
  }
}

const createValidationError = (message, statusCode = 400) => {
  const error = new Error(message);
  error.statusCode = statusCode;
  return error;
};

/**
 * Validate, deduplicate (by sender + room + clientMessageId), persist,
 * and broadcast a chat message to its Socket.IO room.
 */
export const saveAndBroadcastChatMessage = async ({
  senderId,
  room: rawRoom,
  message: rawMessage,
  messageType: rawMessageType,
  attachment = null,
  clientMessageId: rawClientMessageId = null,
  senderName: rawSenderName = null
}) => {
  if (!senderId) {
    throw createValidationError('Authenticated sender is required.', 401);
  }

  const room = normalizeRoomName(rawRoom, { defaultRoom: 'general' });
  if (!room) {
    throw createValidationError('Valid room name is required.', 400);
  }

  const participants = authorizeChatRoom(room, senderId);
  if (participants.length) {
    const users = await User.find({ _id: { $in: participants } }).select('blockedUsers').lean();
    if (users.length !== 2 || users.some((user) =>
      user.blockedUsers?.some((blocked) => participants.includes(String(blocked))))) {
      throw createValidationError('This conversation is unavailable.', 403);
    }
  }

  if (typeof rawMessage !== 'string') {
    throw createValidationError('Message text is required.', 400);
  }
  const message = rawMessage.trim();
  if (!message) {
    throw createValidationError('Message text is required.', 400);
  }
  if (message.length > MAX_MESSAGE_LENGTH) {
    throw createValidationError(`Message cannot exceed ${MAX_MESSAGE_LENGTH} characters.`, 400);
  }
  if (containsObjectionableContent(message)) {
    throw createValidationError('Message violates GRIND-X Community Guidelines.', 400);
  }

  const messageType = rawMessageType === undefined || rawMessageType === null || rawMessageType === ''
    ? 'text'
    : (typeof rawMessageType === 'string' && ALLOWED_MESSAGE_TYPES.has(rawMessageType) ? rawMessageType : null);
  if (!messageType) {
    throw createValidationError('Invalid messageType. Must be text, workout, or pr.', 400);
  }

  const clientMessageId = typeof rawClientMessageId === 'string' && rawClientMessageId.trim()
    ? rawClientMessageId.trim()
    : null;

  if (clientMessageId?.length > 128) {
    throw createValidationError('Invalid client message ID.');
  }
  const deliveryKey = clientMessageId
    ? createHash('sha256').update(JSON.stringify([String(senderId), room, clientMessageId])).digest('hex')
    : undefined;

  if (clientMessageId) {
    const existing = await ChatMessage.findOne({
      sender: senderId,
      room,
      clientMessageId,
      createdAt: { $gt: chatRetentionCutoff() }
    }).populate('sender', 'name profileImage');

    if (existing) {
      return { message: existing, deduplicated: true };
    }
  }

  let senderName = participants.length === 0 && typeof rawSenderName === 'string' && rawSenderName.trim()
    ? rawSenderName.trim()
    : '';
  if (!senderName) {
    const senderUser = await User.findById(senderId).select('name').lean();
    senderName = senderUser?.name?.trim() || 'GRIND-X Athlete';
  }

  let created;
  try {
    created = await ChatMessage.create({
      room,
      sender: senderId,
      senderName,
      message,
      messageType,
      attachment: attachment ?? null,
      clientMessageId,
      deliveryKey
    });
  } catch (error) {
    if (error.code !== 11000 || !deliveryKey) throw error;
    const existing = await ChatMessage.findOne({
      deliveryKey,
      createdAt: { $gt: chatRetentionCutoff() }
    }).populate('sender', 'name profileImage');
    if (!existing) throw createValidationError('This message has expired.', 409);
    return { message: existing, deduplicated: true };
  }

  await created.populate('sender', 'name profileImage');
  const serialized = created.toObject();
  delete serialized.deliveryKey;
  created.deliveryKey = undefined;

  emitChatEvent(room, 'chat:message', {
    room,
    data: serialized,
    message: serialized
  });

  const channel = BUILT_IN_CHAT_ROOMS.find((r) => r.id === room);
  const preview = messageType === 'text' ? message : `Shared ${messageType === 'pr' ? 'a PR' : 'a workout'}`;
  sendSocialNotification({
    recipientIds: participants.length ? participants : null,
    excludeUserId: senderId,
    title: participants.length ? senderName : `${senderName} in #${channel?.name || room}`,
    body: preview.length > 140 ? `${preview.slice(0, 139)}…` : preview,
    data: { type: participants.length ? 'chat_direct' : 'chat_channel', room, dedupKey: String(created._id) }
  }).catch(() => {});

  return { message: created, deduplicated: false };
};

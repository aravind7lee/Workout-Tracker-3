import ChatMessage from '../models/ChatMessage.js';
import User from '../models/User.js';
import { emitToRoom } from './realtimeGateway.js';
import { containsObjectionableContent } from './moderationService.js';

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

  if (clientMessageId) {
    const existing = await ChatMessage.findOne({
      sender: senderId,
      room,
      clientMessageId
    }).populate('sender', 'name profileImage');

    if (existing) {
      return { message: existing, deduplicated: true };
    }
  }

  let senderName = typeof rawSenderName === 'string' && rawSenderName.trim()
    ? rawSenderName.trim()
    : '';
  if (!senderName) {
    const senderUser = await User.findById(senderId).select('name').lean();
    senderName = senderUser?.name?.trim() || 'GRIND-X Athlete';
  }

  const created = await ChatMessage.create({
    room,
    sender: senderId,
    senderName,
    message,
    messageType,
    attachment: attachment ?? null,
    clientMessageId
  });

  await created.populate('sender', 'name profileImage');
  const serialized = created.toObject();

  emitToRoom(toSocketRoomName(room), 'chat:message', {
    room,
    data: serialized,
    message: serialized
  });

  return { message: created, deduplicated: false };
};

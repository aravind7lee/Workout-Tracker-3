let io;
let onlineUsersProvider = null;

const buildEventPayload = (eventType, payload = {}) => ({
  type: eventType,
  ...payload,
  timestamp: new Date().toISOString()
});

/**
 * Initialize the Socket.IO realtime gateway and optional online user counter.
 */
export const initializeRealtimeGateway = (socketServer, options = {}) => {
  io = socketServer;
  onlineUsersProvider = typeof options?.getOnlineUsersCount === 'function'
    ? options.getOnlineUsersCount
    : null;
};

/**
 * Emit a realtime event to a specific authenticated user's socket room.
 */
export const emitToUser = (userId, eventType, payload = {}) => {
  if (!io || !userId) return;
  io.to(`user:${userId.toString()}`).emit(eventType, buildEventPayload(eventType, payload));
};

/**
 * Emit a realtime event to a specific Socket.IO room (e.g. `chat:general`).
 */
export const emitToRoom = (roomName, eventType, payload = {}) => {
  if (!io || !roomName) return;
  io.to(String(roomName)).emit(eventType, buildEventPayload(eventType, payload));
};

/**
 * Emit a realtime event publicly to all connected Socket.IO clients.
 */
export const emitPublic = (eventType, payload = {}) => {
  if (!io) return;
  io.emit(eventType, buildEventPayload(eventType, payload));
};

/**
 * Return the count of unique connected authenticated users.
 */
export const getOnlineUsersCount = () => {
  if (onlineUsersProvider) {
    return onlineUsersProvider();
  }
  if (!io?.sockets?.sockets) return 0;
  const onlineUserIds = new Set();
  for (const socket of io.sockets.sockets.values()) {
    if (socket.userId) {
      onlineUserIds.add(String(socket.userId));
    }
  }
  return onlineUserIds.size;
};

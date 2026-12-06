import test from 'node:test';
import assert from 'node:assert/strict';

import {
  BUILT_IN_CHAT_ROOMS,
  normalizeRoomName,
  saveAndBroadcastChatMessage,
  toSocketRoomName
} from '../services/chatService.js';

test('BUILT_IN_CHAT_ROOMS defines expected core gym channels', () => {
  assert.ok(Array.isArray(BUILT_IN_CHAT_ROOMS));
  assert.deepEqual(
    BUILT_IN_CHAT_ROOMS.map((room) => room.id),
    ['general', 'prs', 'nutrition', 'form-check']
  );

  for (const room of BUILT_IN_CHAT_ROOMS) {
    assert.equal(typeof room.name, 'string');
    assert.ok(room.name.trim().length > 0);
    assert.equal(typeof room.description, 'string');
    assert.ok(room.description.trim().length > 0);
  }
});

test('toSocketRoomName prefixes logical room IDs with chat:', () => {
  assert.equal(toSocketRoomName('general'), 'chat:general');
  assert.equal(toSocketRoomName('form-check'), 'chat:form-check');
});

test('normalizeRoomName trims valid rooms, applies defaultRoom, and rejects invalid input', () => {
  assert.equal(normalizeRoomName(undefined), null);
  assert.equal(normalizeRoomName(null), null);
  assert.equal(normalizeRoomName(''), null);
  assert.equal(normalizeRoomName(undefined, { defaultRoom: 'general' }), 'general');
  assert.equal(normalizeRoomName('', { defaultRoom: 'general' }), 'general');

  assert.equal(normalizeRoomName('  prs  '), 'prs');
  assert.equal(normalizeRoomName('form-check'), 'form-check');

  assert.equal(normalizeRoomName(123), null);
  assert.equal(normalizeRoomName('   '), null);
  assert.equal(normalizeRoomName('a'.repeat(101)), null);
  assert.equal(normalizeRoomName('general\nroom'), null);
  assert.equal(normalizeRoomName('general\rroom'), null);
  assert.equal(normalizeRoomName('general\0room'), null);
});

test('saveAndBroadcastChatMessage enforces auth, room, text, length, type, and moderation guards', async () => {
  await assert.rejects(
    () => saveAndBroadcastChatMessage({ senderId: null, room: 'general', message: 'hi' }),
    (err) => err.statusCode === 401 && /Authenticated sender is required/i.test(err.message)
  );

  await assert.rejects(
    () => saveAndBroadcastChatMessage({ senderId: 'user-1', room: 'bad\nroom', message: 'hi' }),
    (err) => err.statusCode === 400 && /Valid room name is required/i.test(err.message)
  );

  await assert.rejects(
    () => saveAndBroadcastChatMessage({ senderId: 'user-1', room: 'general', message: 42 }),
    (err) => err.statusCode === 400 && /Message text is required/i.test(err.message)
  );

  await assert.rejects(
    () => saveAndBroadcastChatMessage({ senderId: 'user-1', room: 'general', message: '   ' }),
    (err) => err.statusCode === 400 && /Message text is required/i.test(err.message)
  );

  await assert.rejects(
    () => saveAndBroadcastChatMessage({
      senderId: 'user-1',
      room: 'general',
      message: 'x'.repeat(1501)
    }),
    (err) => err.statusCode === 400 && /1500/.test(err.message)
  );

  await assert.rejects(
    () => saveAndBroadcastChatMessage({
      senderId: 'user-1',
      room: 'general',
      message: 'you should kys'
    }),
    (err) => err.statusCode === 400 && /Community Guidelines/i.test(err.message)
  );

  await assert.rejects(
    () => saveAndBroadcastChatMessage({
      senderId: 'user-1',
      room: 'general',
      message: 'Great lift!',
      messageType: 'invalid_type'
    }),
    (err) => err.statusCode === 400 && /Invalid messageType/i.test(err.message)
  );
});

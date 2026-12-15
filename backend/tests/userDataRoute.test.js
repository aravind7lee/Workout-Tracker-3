import test from 'node:test';
import assert from 'node:assert/strict';
import express from 'express';
import jwt from 'jsonwebtoken';

process.env.JWT_SECRET = 'test-secret';
const { default: UserData } = await import('../models/UserData.js');
const { default: router } = await import('../routes/userData.js');
const { initializeRealtimeGateway } = await import('../services/realtimeGateway.js');

// An in-memory stand-in for the collection, so the route runs without a database.
const rows = new Map();
const keyOf = (q) => `${q.user}|${q.key}`;
UserData.findOne = (q) => ({ lean: async () => rows.get(keyOf(q)) || null });
UserData.countDocuments = async (q) => [...rows.values()].filter((r) => String(r.user) === String(q.user)).length;
UserData.find = (q) => {
  let list = [...rows.values()].filter((r) => String(r.user) === String(q.user) && r.updatedAtMs > q.updatedAtMs.$gt);
  const chain = { sort: () => { list = list.sort((a, b) => a.updatedAtMs - b.updatedAtMs); return chain; }, limit: () => chain, lean: async () => list };
  return chain;
};
UserData.findOneAndUpdate = (q, update) => ({
  lean: async () => {
    const row = { user: q.user, key: q.key, ...update.$set };
    rows.set(keyOf(q), row);
    return row;
  }
});

const emitted = [];
initializeRealtimeGateway({ to: (room) => ({ emit: (type, payload) => emitted.push({ room, type, payload }) }) });

const app = express();
app.use(express.json({ limit: '10mb' }));
app.use('/api/user-data', router);
const server = app.listen(0);
const base = `http://127.0.0.1:${server.address().port}/api/user-data`;
const token = (id) => jwt.sign({ id }, 'test-secret');
const call = (method, path, who, body) => fetch(base + path, {
  method,
  headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token(who)}` },
  body: body ? JSON.stringify(body) : undefined
}).then(async (r) => ({ status: r.status, body: await r.json() }));

test.after(() => server.close());

test('a change on one device reaches another device of the same account', async () => {
  const saved = await call('PUT', '/settings', 'user-a', { value: { units: 'imperial' }, updatedAt: 1000 });
  assert.equal(saved.status, 200);
  assert.equal(saved.body.applied, true);
  assert.deepEqual(emitted.at(-1), {
    room: 'user:user-a', type: 'userdata_updated',
    payload: { type: 'userdata_updated', key: 'settings', updatedAt: 1000, device: '', timestamp: emitted.at(-1).payload.timestamp }
  });
  const pulled = await call('GET', '?since=0', 'user-a');
  assert.deepEqual(pulled.body.items, [{ key: 'settings', value: { units: 'imperial' }, deleted: false, updatedAt: 1000 }]);
});

test('an older change does not overwrite a newer one', async () => {
  await call('PUT', '/step_goal', 'user-a', { value: 12000, updatedAt: 5000 });
  const stale = await call('PUT', '/step_goal', 'user-a', { value: 4000, updatedAt: 4000 });
  assert.equal(stale.body.applied, false);
  assert.equal(stale.body.item.value, 12000);
});

test('accounts never see each other\'s data', async () => {
  const other = await call('GET', '?since=0', 'user-b');
  assert.deepEqual(other.body.items, []);
});

test('deletions travel to the other devices', async () => {
  await call('PUT', '/meal_template:t1', 'user-a', { value: { name: 'Oats' }, updatedAt: 6000 });
  await call('PUT', '/meal_template:t1', 'user-a', { deleted: true, updatedAt: 7000 });
  const pulled = await call('GET', '?since=6500', 'user-a');
  assert.deepEqual(pulled.body.items, [{ key: 'meal_template:t1', value: null, deleted: true, updatedAt: 7000 }]);
});

test('bad keys, missing values and huge values are refused', async () => {
  assert.equal((await call('PUT', '/not_a_key', 'user-a', { value: 1, updatedAt: 1 })).status, 400);
  assert.equal((await call('PUT', '/settings', 'user-a', { updatedAt: 1 })).status, 400);
  assert.equal((await call('PUT', '/settings', 'user-a', { value: 'x'.repeat(300 * 1024), updatedAt: 1 })).status, 400);
});

test('a request without a token is refused', async () => {
  const res = await fetch(base);
  assert.equal(res.status, 401);
});

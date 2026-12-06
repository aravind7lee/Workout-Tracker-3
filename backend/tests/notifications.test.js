import test from 'node:test';
import assert from 'node:assert/strict';
import express from 'express';
import jwt from 'jsonwebtoken';
import { parseServiceAccountFromEnv } from '../services/firebaseAdmin.js';
import { createNotificationService } from '../services/notificationService.js';
import notificationRoutes from '../routes/notifications.js';

const createInMemoryStore = ({ users = {} } = {}) => {
  const tokenDocs = [];
  const dispatchLogs = new Set();
  let idSeq = 1;

  const DeviceTokenModel = {
    async findOneAndUpdate(filter, update) {
      const idx = tokenDocs.findIndex((d) => d.token === filter.token);
      if (idx >= 0) {
        Object.assign(tokenDocs[idx], update.$set);
        return { ...tokenDocs[idx] };
      }
      const doc = {
        _id: `tok_${idSeq++}`,
        token: filter.token,
        ...update.$set
      };
      tokenDocs.push(doc);
      return { ...doc };
    },
    async updateMany(filter, update) {
      for (const doc of tokenDocs) {
        if (
          doc.user === filter.user &&
          doc.deviceId === filter.deviceId &&
          doc.token !== filter.token.$ne &&
          doc.isActive === filter.isActive
        ) {
          Object.assign(doc, update.$set);
        }
      }
    },
    async findOneAndDelete(filter) {
      const idx = tokenDocs.findIndex(
        (d) => d.user === String(filter.user) && d.token === filter.token
      );
      if (idx < 0) return null;
      return tokenDocs.splice(idx, 1)[0];
    },
    find(filter) {
      const filtered = tokenDocs.filter((d) => {
        if (filter.user !== undefined && d.user !== String(filter.user)) return false;
        if (filter.isActive !== undefined && d.isActive !== filter.isActive) return false;
        return true;
      });
      const chain = {
        _rows: filtered,
        select() {
          return this;
        },
        sort() {
          return this;
        },
        limit(n) {
          this._rows = this._rows.slice(0, n);
          return this;
        },
        async lean() {
          return this._rows.map((r) => ({ ...r }));
        }
      };
      return chain;
    },
    async deleteMany(filter) {
      const toRemove = new Set(filter.token?.$in || []);
      for (let i = tokenDocs.length - 1; i >= 0; i--) {
        if (tokenDocs[i].user === String(filter.user) && toRemove.has(tokenDocs[i].token)) {
          tokenDocs.splice(i, 1);
        }
      }
    },
    async updateOne(filter, update) {
      const doc = tokenDocs.find(
        (d) => d.user === String(filter.user) && d.token === filter.token
      );
      if (!doc) return;
      if (update.$inc?.failureCount) {
        doc.failureCount = (doc.failureCount || 0) + update.$inc.failureCount;
      }
      if (update.$set) {
        Object.assign(doc, update.$set);
      }
    }
  };

  const NotificationDispatchModel = {
    async create({ user, dedupKey }) {
      const composite = `${user}::${dedupKey}`;
      if (dispatchLogs.has(composite)) {
        const err = new Error('Duplicate dispatch key');
        err.code = 11000;
        throw err;
      }
      dispatchLogs.add(composite);
      return { user, dedupKey };
    }
  };

  const UserModel = {
    findById(id) {
      return {
        select() {
          return this;
        },
        async lean() {
          return users[String(id)] || null;
        }
      };
    }
  };

  return { tokenDocs, dispatchLogs, DeviceTokenModel, NotificationDispatchModel, UserModel };
};

test('parseServiceAccountFromEnv safely returns null when no credentials exist and parses JSON/base64/fields cleanly', () => {
  assert.equal(parseServiceAccountFromEnv({}), null);

  const fromJson = parseServiceAccountFromEnv({
    FIREBASE_SERVICE_ACCOUNT_JSON: JSON.stringify({
      project_id: 'grindx-prod',
      client_email: 'firebase-admin@grindx-prod.iam.gserviceaccount.com',
      private_key: '-----BEGIN PRIVATE KEY-----\\nABC\\n-----END PRIVATE KEY-----\\n'
    })
  });
  assert.equal(fromJson.project_id, 'grindx-prod');
  assert.ok(fromJson.private_key.includes('\nABC\n'));

  const encoded = Buffer.from(
    JSON.stringify({
      project_id: 'grindx-b64',
      client_email: 'admin@grindx-b64.iam.gserviceaccount.com',
      private_key: '-----BEGIN KEY-----\\nXYZ\\n-----END KEY-----'
    }),
    'utf8'
  ).toString('base64');
  const fromB64 = parseServiceAccountFromEnv({ FIREBASE_SERVICE_ACCOUNT_BASE64: encoded });
  assert.equal(fromB64.project_id, 'grindx-b64');

  const fromFields = parseServiceAccountFromEnv({
    FIREBASE_PROJECT_ID: 'grindx-fields',
    FIREBASE_CLIENT_EMAIL: 'svc@grindx-fields.iam.gserviceaccount.com',
    FIREBASE_PRIVATE_KEY: 'line1\\nline2'
  });
  assert.equal(fromFields.project_id, 'grindx-fields');
  assert.equal(fromFields.private_key, 'line1\nline2');
});

test('enforces strict user ownership, device rotation, and cross-account token reassignment', async () => {
  const store = createInMemoryStore();
  const service = createNotificationService({
    DeviceTokenModel: store.DeviceTokenModel,
    NotificationDispatchModel: store.NotificationDispatchModel,
    UserModel: store.UserModel,
    getMessaging: () => null
  });

  await assert.rejects(
    () => service.registerDeviceToken({ userId: 'u1', token: 'short token' }),
    /Malformed FCM device token|Valid FCM/
  );

  // User 1 registers Phone A (token-1) and Tablet B (token-tablet)
  await service.registerDeviceToken({
    userId: 'u1',
    token: 'fcm_token_user1_phone_initial_12345',
    platform: 'android',
    deviceId: 'phone-a'
  });
  await service.registerDeviceToken({
    userId: 'u1',
    token: 'fcm_token_user1_tablet_1234567890',
    platform: 'ios',
    deviceId: 'tablet-b'
  });

  // Token rotation on same phone-a deactivates the old token for phone-a
  await service.registerDeviceToken({
    userId: 'u1',
    token: 'fcm_token_user1_phone_rotated_12345',
    platform: 'android',
    deviceId: 'phone-a'
  });

  const activeU1 = store.tokenDocs.filter((d) => d.user === 'u1' && d.isActive);
  assert.equal(activeU1.length, 2);
  assert.ok(!activeU1.some((d) => d.token === 'fcm_token_user1_phone_initial_12345'));

  // Account switch on phone-a: User 2 registers rotated token -> ownership reassigns cleanly to User 2
  await service.registerDeviceToken({
    userId: 'u2',
    token: 'fcm_token_user1_phone_rotated_12345',
    platform: 'android',
    deviceId: 'phone-a'
  });

  const postSwitchU1 = store.tokenDocs.filter((d) => d.user === 'u1' && d.isActive);
  const postSwitchU2 = store.tokenDocs.filter((d) => d.user === 'u2' && d.isActive);
  assert.equal(postSwitchU1.length, 1);
  assert.equal(postSwitchU1[0].token, 'fcm_token_user1_tablet_1234567890');
  assert.equal(postSwitchU2.length, 1);
  assert.equal(postSwitchU2[0].token, 'fcm_token_user1_phone_rotated_12345');

  // Security: User 1 CANNOT unregister User 2's token
  const crossDelete = await service.unregisterDeviceToken({
    userId: 'u1',
    token: 'fcm_token_user1_phone_rotated_12345'
  });
  assert.equal(crossDelete.deleted, false);
  assert.equal(store.tokenDocs.filter((d) => d.user === 'u2').length, 1);

  // User 2 cleanly unregisters their own token on logout
  const ownDelete = await service.unregisterDeviceToken({
    userId: 'u2',
    token: 'fcm_token_user1_phone_rotated_12345'
  });
  assert.equal(ownDelete.deleted, true);
});

test('targets only affected user devices, enforces preferences, prevents duplicate sends, and cleans up invalid tokens + retries transient errors', async () => {
  const store = createInMemoryStore({
    users: {
      u1: { notifications: { pushNotifications: true, achievementAlerts: true } },
      u2: { notifications: { pushNotifications: true, achievementAlerts: true } },
      uMuted: { notifications: { pushNotifications: false, achievementAlerts: true } }
    }
  });

  const sentBatches = [];
  let attemptCount = 0;
  const fakeMessaging = {
    async sendEachForMulticast(msg) {
      attemptCount += 1;
      sentBatches.push(msg);

      // Simulate token 0 permanently invalid, token 1 transient unavailable on first attempt then succeeds
      if (attemptCount === 1 && msg.tokens.length === 2) {
        return {
          responses: [
            { success: false, error: { code: 'messaging/registration-token-not-registered' } },
            { success: false, error: { code: 'messaging/unavailable' } }
          ]
        };
      }
      return {
        responses: msg.tokens.map(() => ({ success: true, messageId: `msg_${attemptCount}` }))
      };
    }
  };

  const service = createNotificationService({
    DeviceTokenModel: store.DeviceTokenModel,
    NotificationDispatchModel: store.NotificationDispatchModel,
    UserModel: store.UserModel,
    getMessaging: () => fakeMessaging,
    sleep: async () => {}
  });

  await service.registerDeviceToken({
    userId: 'u1',
    token: 'u1_stale_invalid_token_1234567890'
  });
  await service.registerDeviceToken({
    userId: 'u1',
    token: 'u1_valid_active_token_1234567890'
  });
  await service.registerDeviceToken({
    userId: 'u2',
    token: 'u2_other_user_token_123456789012'
  });
  await service.registerDeviceToken({
    userId: 'uMuted',
    token: 'u_muted_user_token_1234567890123'
  });

  // Muted user gets 0 sends
  const mutedRes = await service.notifyWorkoutCompleted({
    userId: 'uMuted',
    workout: {
      _id: 'w0',
      title: 'Private Leg Day 220kg Squat',
      durationMinutes: 50,
      completed: true,
      status: 'completed'
    }
  });
  assert.equal(mutedRes.workoutPush.sent, false);
  assert.equal(mutedRes.workoutPush.reason, 'disabled_by_user');
  assert.equal(sentBatches.length, 0);

  // User 1 workout completion targets ONLY u1 tokens, cleans invalid token, retries transient token, and keeps body privacy-safe
  const firstResult = await service.notifyWorkoutCompleted({
    userId: 'u1',
    workout: {
      _id: 'w1',
      clientLocalId: 'local-w1',
      title: 'Heavy Bench 140kg Secret Program',
      durationMinutes: 42,
      completed: true,
      status: 'completed'
    },
    streakInfo: { currentStreak: 7 },
    achievements: [{ title: 'Consistency King' }]
  });

  assert.equal(firstResult.workoutPush.sent, true);
  assert.equal(firstResult.workoutPush.deliveredCount, 1);
  assert.equal(firstResult.workoutPush.removedInvalidTokensCount, 1);
  assert.ok(!sentBatches.some((b) => b.tokens.includes('u2_other_user_token_123456789012')));
  assert.ok(!sentBatches[0].notification.body.includes('140kg'));
  assert.ok(!sentBatches[0].notification.body.includes('Secret Program'));
  assert.equal(sentBatches[0].data.route, 'workout_details');
  assert.equal(sentBatches[0].android.notification.channelId, 'grindx_training_updates');

  // Verify stale invalid token was removed from u1 while active token remains
  const remainingU1Tokens = store.tokenDocs.filter((d) => d.user === 'u1');
  assert.equal(remainingU1Tokens.length, 1);
  assert.equal(remainingU1Tokens[0].token, 'u1_valid_active_token_1234567890');

  // Retrying the same workout sync is deduplicated cleanly (no duplicate push!)
  const batchCountBeforeRetry = sentBatches.length;
  const duplicateResult = await service.notifyWorkoutCompleted({
    userId: 'u1',
    workout: {
      _id: 'w1',
      clientLocalId: 'local-w1',
      title: 'Heavy Bench 140kg Secret Program',
      durationMinutes: 42,
      completed: true,
      status: 'completed'
    },
    streakInfo: { currentStreak: 7 },
    achievements: [{ title: 'Consistency King' }]
  });
  assert.equal(duplicateResult.workoutPush.deduplicated, true);
  assert.equal(duplicateResult.milestonePush.deduplicated, true);
  assert.equal(sentBatches.length, batchCountBeforeRetry);
});

test('/api/notifications routes enforce JWT authentication middleware strictly', async () => {
  process.env.JWT_SECRET = process.env.JWT_SECRET || 'unit_test_jwt_secret';
  const app = express();
  app.use(express.json());
  app.use('/api/notifications', notificationRoutes);

  const server = app.listen(0);
  const port = server.address().port;
  try {
    const unauthPost = await fetch(`http://127.0.0.1:${port}/api/notifications/tokens`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ token: 'some_fake_token_12345678901234567890' })
    });
    assert.equal(unauthPost.status, 401);

    const unauthDel = await fetch(`http://127.0.0.1:${port}/api/notifications/tokens`, {
      method: 'DELETE',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ token: 'some_fake_token_12345678901234567890' })
    });
    assert.equal(unauthDel.status, 401);

    const validJwt = jwt.sign({ id: '507f1f77bcf86cd799439011' }, process.env.JWT_SECRET);
    const badInputRes = await fetch(`http://127.0.0.1:${port}/api/notifications/tokens`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${validJwt}`
      },
      body: JSON.stringify({ token: 'bad' })
    });
    assert.equal(badInputRes.status, 400);
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
});

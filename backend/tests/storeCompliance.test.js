import test from 'node:test';
import assert from 'node:assert/strict';
import { deleteUserAccount } from '../services/accountDeletionService.js';
import {
  containsObjectionableContent,
  createModerationReport,
  blockUserForViewer,
  unblockUserForViewer
} from '../services/moderationService.js';

function createModelStub(calls, name) {
  return {
    async deleteMany(filter) {
      calls.push({ model: name, op: 'deleteMany', filter });
      return { deletedCount: 1 };
    },
    async updateMany(filter, update) {
      calls.push({ model: name, op: 'updateMany', filter, update });
      return { modifiedCount: 1 };
    },
    async deleteOne(filter) {
      calls.push({ model: name, op: 'deleteOne', filter });
      return { deletedCount: 1 };
    }
  };
}

test('deleteUserAccount rejects missing password and invalid password', async () => {
  await assert.rejects(
    () =>
      deleteUserAccount({
        userId: '507f1f77bcf86cd799439011',
        password: '',
        deps: {}
      }),
    (err) => err.statusCode === 400
  );

  await assert.rejects(
    () =>
      deleteUserAccount({
        userId: '507f1f77bcf86cd799439011',
        password: 'wrong-password',
        deps: {
          User: {
            async findById() {
              return { _id: '507f1f77bcf86cd799439011', password: 'hashed-password' };
            }
          },
          comparePassword: async () => false
        }
      }),
    (err) => err.statusCode === 401
  );
});

test('deleteUserAccount removes user and all owned collections when verified', async () => {
  const calls = [];
  const userStub = {
    ...createModelStub(calls, 'User'),
    async findById(id) {
      return { _id: id, password: 'hashed-password' };
    }
  };

  const result = await deleteUserAccount({
    userId: '507f1f77bcf86cd799439011',
    password: 'correct-password',
    deps: {
      User: userStub,
      Workout: createModelStub(calls, 'Workout'),
      Plan: createModelStub(calls, 'Plan'),
      Achievement: createModelStub(calls, 'Achievement'),
      BodyMetric: createModelStub(calls, 'BodyMetric'),
      DailyStepLog: createModelStub(calls, 'DailyStepLog'),
      CardioSession: createModelStub(calls, 'CardioSession'),
      ChatMessage: createModelStub(calls, 'ChatMessage'),
      Post: createModelStub(calls, 'Post'),
      Meal: createModelStub(calls, 'Meal'),
      NutritionGoal: createModelStub(calls, 'NutritionGoal'),
      Review: createModelStub(calls, 'Review'),
      DeviceToken: createModelStub(calls, 'DeviceToken'),
      NotificationDispatch: createModelStub(calls, 'NotificationDispatch'),
      ModerationReport: createModelStub(calls, 'ModerationReport'),
      comparePassword: async () => true
    }
  });

  assert.equal(result.deleted, true);
  assert.ok(calls.some((c) => c.model === 'Workout' && c.op === 'deleteMany'));
  assert.ok(calls.some((c) => c.model === 'CardioSession' && c.op === 'deleteMany'));
  assert.ok(calls.some((c) => c.model === 'DailyStepLog' && c.op === 'deleteMany'));
  assert.ok(calls.some((c) => c.model === 'ChatMessage' && c.op === 'deleteMany'));
  assert.ok(calls.some((c) => c.model === 'DeviceToken' && c.op === 'deleteMany'));
  assert.ok(calls.some((c) => c.model === 'User' && c.op === 'deleteOne'));
});

test('containsObjectionableContent blocks severe abuse without blocking exercise terms', () => {
  assert.equal(containsObjectionableContent('Deadlift PR 180kg and Assault Bike intervals!'), false);
  assert.equal(containsObjectionableContent('Snatch grip pulls feel smooth today'), false);
  assert.equal(containsObjectionableContent('kys loser'), true);
});

test('moderation report and user block validation enforce safety rules', async () => {
  await assert.rejects(
    () =>
      createModerationReport({
        reporterId: '507f1f77bcf86cd799439011',
        targetType: 'invalid',
        targetId: '123',
        reason: 'spam'
      }),
    (err) => err.statusCode === 400
  );

  const report = await createModerationReport({
    reporterId: '507f1f77bcf86cd799439011',
    targetType: 'post',
    targetId: '507f1f77bcf86cd799439099',
    targetUserId: '507f1f77bcf86cd799439022',
    reason: 'harassment',
    details: 'Abusive reply',
    ModerationReportModel: {
      async findOneAndUpdate(query, update) {
        return { _id: 'rep_1', ...query, ...update.$set };
      }
    }
  });
  assert.equal(report._id, 'rep_1');
  assert.equal(report.reason, 'harassment');

  await assert.rejects(
    () =>
      blockUserForViewer({
        viewerId: '507f1f77bcf86cd799439011',
        targetUserId: '507f1f77bcf86cd799439011',
        UserModel: {}
      }),
    (err) => err.statusCode === 400
  );

  const blocked = await blockUserForViewer({
    viewerId: '507f1f77bcf86cd799439011',
    targetUserId: '507f1f77bcf86cd799439022',
    UserModel: {
      async findByIdAndUpdate() {
        return { blockedUsers: ['507f1f77bcf86cd799439022'] };
      }
    }
  });
  assert.deepEqual(blocked, ['507f1f77bcf86cd799439022']);

  const afterUnblock = await unblockUserForViewer({
    viewerId: '507f1f77bcf86cd799439011',
    targetUserId: '507f1f77bcf86cd799439022',
    UserModel: {
      async findByIdAndUpdate() {
        return { blockedUsers: [] };
      }
    }
  });
  assert.deepEqual(afterUnblock, []);
});

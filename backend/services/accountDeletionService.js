import bcrypt from 'bcryptjs';
import User from '../models/User.js';
import Workout from '../models/Workout.js';
import Plan from '../models/Plan.js';
import Achievement from '../models/Achievement.js';
import BodyMetric from '../models/BodyMetric.js';
import { DailyStepLog, CardioSession } from '../models/CardioActivity.js';
import ChatMessage from '../models/ChatMessage.js';
import Post from '../models/Post.js';
import Meal from '../models/Meal.js';
import NutritionGoal from '../models/NutritionGoal.js';
import Review from '../models/Review.js';
import DeviceToken from '../models/DeviceToken.js';
import NotificationDispatch from '../models/NotificationDispatch.js';
import ModerationReport from '../models/ModerationReport.js';

function createHttpError(message, statusCode) {
  const err = new Error(message);
  err.statusCode = statusCode;
  return err;
}

const DEFAULT_DEPS = {
  User,
  Workout,
  Plan,
  Achievement,
  BodyMetric,
  DailyStepLog,
  CardioSession,
  ChatMessage,
  Post,
  Meal,
  NutritionGoal,
  Review,
  DeviceToken,
  NotificationDispatch,
  ModerationReport,
  comparePassword: (plain, hash) => bcrypt.compare(plain, hash)
};

/**
 * Permanently delete an authenticated user's account and all user-owned cloud data
 * across every persisted collection. Password verification prevents accidental or
 * unauthorized deletion from a stale token.
 */
export async function deleteUserAccount({
  userId,
  password,
  deps = {}
}) {
  const d = { ...DEFAULT_DEPS, ...deps };

  if (!userId) {
    throw createHttpError('Authenticated user is required.', 401);
  }
  if (typeof password !== 'string' || !password.trim()) {
    throw createHttpError('Current password is required to delete your account.', 400);
  }

  const user = await d.User.findById(userId);
  if (!user) {
    throw createHttpError('User account not found.', 404);
  }

  const passwordValid = await d.comparePassword(password, user.password);
  if (!passwordValid) {
    throw createHttpError('Incorrect password. Account deletion cancelled.', 401);
  }

  const results = await Promise.all([
    d.Workout.deleteMany({ user: userId }),
    d.Plan.deleteMany({ user: userId }),
    d.Achievement.deleteMany({ user: userId }),
    d.BodyMetric.deleteMany({ user: userId }),
    d.DailyStepLog.deleteMany({ user: userId }),
    d.CardioSession.deleteMany({ user: userId }),
    d.ChatMessage.deleteMany({ sender: userId }),
    d.Post.deleteMany({ user: userId }),
    d.Post.updateMany(
      {},
      {
        $pull: {
          likes: userId,
          comments: { user: userId }
        }
      }
    ),
    d.Meal.deleteMany({ userId }),
    d.NutritionGoal.deleteMany({ userId }),
    d.Review.deleteMany({ userId }),
    d.DeviceToken.deleteMany({ user: userId }),
    d.NotificationDispatch.deleteMany({ user: userId }),
    d.ModerationReport.deleteMany({ reporter: userId }),
    d.User.updateMany(
      { blockedUsers: userId },
      { $pull: { blockedUsers: userId } }
    )
  ]);

  await d.User.deleteOne({ _id: userId });

  return {
    deleted: true,
    userId: String(userId),
    collectionsCleared: results.length + 1
  };
}

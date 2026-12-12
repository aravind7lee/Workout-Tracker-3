import DeviceToken from '../models/DeviceToken.js';
import NotificationDispatch from '../models/NotificationDispatch.js';
import User from '../models/User.js';
import { getFirebaseMessaging } from './firebaseAdmin.js';

export const ANDROID_NOTIFICATION_CHANNEL_ID = 'grindx_training_updates';
export const MILESTONE_STREAKS = new Set([3, 7, 14, 21, 30, 60, 100, 365]);

const ALLOWED_PLATFORMS = new Set(['android', 'ios', 'web', 'unknown']);
const PERMANENT_TOKEN_ERRORS = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
  'messaging/mismatched-credential'
]);
const TRANSIENT_ERROR_CODES = new Set([
  'messaging/unavailable',
  'messaging/internal-error',
  'messaging/server-unavailable',
  'messaging/quota-exceeded'
]);

const sanitizeDataMap = (rawData = {}) => {
  const out = {};
  if (!rawData || typeof rawData !== 'object') return out;
  for (const [k, v] of Object.entries(rawData)) {
    if (v === undefined || v === null) continue;
    const key = String(k).trim().slice(0, 64);
    if (!key) continue;
    out[key] = String(v).trim().slice(0, 500);
  }
  return out;
};

const chunkArray = (arr, size) => {
  const chunks = [];
  for (let i = 0; i < arr.length; i += size) {
    chunks.push(arr.slice(i, i + size));
  }
  return chunks;
};

const defaultSleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

const createValidationError = (message, statusCode = 400) => {
  const err = new Error(message);
  err.statusCode = statusCode;
  return err;
};

export const validateDeviceTokenInput = ({ token, platform, deviceId, deviceName, appVersion }) => {
  if (typeof token !== 'string') {
    throw createValidationError('Valid FCM device token is required.');
  }
  const cleanToken = token.trim();
  if (cleanToken.length < 20 || cleanToken.length > 4096 || /\s/.test(cleanToken)) {
    throw createValidationError('Malformed FCM device token.');
  }
  const rawPlatform = typeof platform === 'string' ? platform.trim().toLowerCase() : 'unknown';
  const cleanPlatform = ALLOWED_PLATFORMS.has(rawPlatform) ? rawPlatform : 'unknown';
  const cleanDeviceId = typeof deviceId === 'string' && deviceId.trim()
    ? deviceId.trim().slice(0, 160)
    : null;
  const cleanDeviceName = typeof deviceName === 'string' && deviceName.trim()
    ? deviceName.trim().slice(0, 120)
    : null;
  const cleanAppVersion = typeof appVersion === 'string' && appVersion.trim()
    ? appVersion.trim().slice(0, 40)
    : null;

  return {
    token: cleanToken,
    platform: cleanPlatform,
    deviceId: cleanDeviceId,
    deviceName: cleanDeviceName,
    appVersion: cleanAppVersion
  };
};

/**
 * Create a notification service instance (default uses real Mongoose models and Firebase Admin).
 * Accepting explicit dependencies allows isolated unit tests without live network or DB calls.
 */
export const createNotificationService = ({
  DeviceTokenModel = DeviceToken,
  NotificationDispatchModel = NotificationDispatch,
  UserModel = User,
  getMessaging = getFirebaseMessaging,
  sleep = defaultSleep
} = {}) => {
  const registerDeviceToken = async ({
    userId,
    token,
    platform = 'unknown',
    deviceId = null,
    deviceName = null,
    appVersion = null
  }) => {
    if (!userId) {
      throw createValidationError('Authenticated user is required.', 401);
    }

    const clean = validateDeviceTokenInput({ token, platform, deviceId, deviceName, appVersion });
    const uid = String(userId);

    // Reassign token ownership cleanly if this device previously belonged to another account.
    const doc = await DeviceTokenModel.findOneAndUpdate(
      { token: clean.token },
      {
        $set: {
          user: uid,
          platform: clean.platform,
          deviceId: clean.deviceId,
          deviceName: clean.deviceName,
          appVersion: clean.appVersion,
          isActive: true,
          lastSeenAt: new Date(),
          failureCount: 0,
          lastErrorCode: null
        }
      },
      { upsert: true, new: true, setDefaultsOnInsert: true }
    );

    if (clean.deviceId) {
      await DeviceTokenModel.updateMany(
        {
          user: uid,
          deviceId: clean.deviceId,
          token: { $ne: clean.token },
          isActive: true
        },
        { $set: { isActive: false } }
      );
    }

    return doc;
  };

  const unregisterDeviceToken = async ({ userId, token }) => {
    if (!userId) {
      throw createValidationError('Authenticated user is required.', 401);
    }
    if (typeof token !== 'string' || !token.trim()) {
      throw createValidationError('Device token is required.');
    }
    // Strictly scope deletion to the authenticated user so no user can remove another's token.
    const deleted = await DeviceTokenModel.findOneAndDelete({
      user: String(userId),
      token: token.trim()
    });
    return { deleted: Boolean(deleted) };
  };

  const getUserNotificationOverview = async (userId) => {
    const uid = String(userId);
    const [user, activeDevices] = await Promise.all([
      UserModel.findById(uid).select('notifications').lean(),
      DeviceTokenModel.find({ user: uid, isActive: true })
        .select('platform deviceName appVersion lastSeenAt createdAt')
        .sort({ lastSeenAt: -1 })
        .lean()
    ]);

    return {
      preferences: user?.notifications || {
        emailNotifications: true,
        pushNotifications: true,
        workoutReminders: true,
        mealReminders: false,
        achievementAlerts: true
      },
      registeredDevicesCount: activeDevices.length,
      devices: activeDevices.map((d) => ({
        id: String(d._id),
        platform: d.platform,
        deviceName: d.deviceName || null,
        appVersion: d.appVersion || null,
        lastSeenAt: d.lastSeenAt
      }))
    };
  };

  const sendNotificationToUser = async ({
    userId,
    eventType = 'workout_completed',
    title,
    body,
    data = {},
    dedupKey = null,
    preferenceKey = null
  }) => {
    if (!userId) {
      return { sent: false, reason: 'missing_user', deliveredCount: 0 };
    }
    const uid = String(userId);

    // 1. Respect user notification preferences stored on their account.
    const user = await UserModel.findById(uid).select('notifications').lean();
    if (!user) {
      return { sent: false, reason: 'user_not_found', deliveredCount: 0 };
    }
    const prefs = user.notifications || {};
    if (prefs.pushNotifications === false) {
      return { sent: false, reason: 'disabled_by_user', deliveredCount: 0 };
    }
    if (preferenceKey && prefs[preferenceKey] === false) {
      return { sent: false, reason: `disabled_${preferenceKey}`, deliveredCount: 0 };
    }

    // 2. Ensure Firebase Admin SDK is configured before consuming dispatch logs or sending.
    const messaging = getMessaging();
    if (!messaging) {
      return { sent: false, configured: false, reason: 'fcm_not_configured', deliveredCount: 0 };
    }

    // 3. Query only active tokens owned by this specific user.
    const tokenDocs = await DeviceTokenModel.find({ user: uid, isActive: true })
      .select('token platform')
      .limit(500)
      .lean();
    const tokens = tokenDocs.map((d) => d.token).filter(Boolean);
    if (tokens.length === 0) {
      return { sent: false, configured: true, reason: 'no_registered_devices', deliveredCount: 0 };
    }

    // 4. Atomic deduplication claim prevents double push on retried requests/sync flushes.
    if (dedupKey) {
      try {
        await NotificationDispatchModel.create({
          user: uid,
          dedupKey: String(dedupKey).slice(0, 180),
          eventType
        });
      } catch (err) {
        if (err?.code === 11000) {
          return { sent: false, configured: true, deduplicated: true, reason: 'duplicate_suppressed', deliveredCount: 0 };
        }
        throw err;
      }
    }

    const sanitizedData = sanitizeDataMap({
      ...data,
      eventType
    });

    const batches = chunkArray(tokens, 500);
    let deliveredCount = 0;
    let failedCount = 0;
    const removedTokens = [];
    const lastErrorCodes = [];

    for (const batchTokens of batches) {
      let pendingTokens = [...batchTokens];
      for (let attempt = 1; attempt <= 3 && pendingTokens.length > 0; attempt++) {
        const message = {
          tokens: pendingTokens,
          notification: {
            title: String(title || 'GRIND-X').slice(0, 100),
            body: String(body || '').slice(0, 220)
          },
          data: sanitizedData,
          android: {
            priority: 'high',
            notification: {
              channelId: ANDROID_NOTIFICATION_CHANNEL_ID,
              sound: 'default'
            }
          },
          apns: {
            headers: {
              'apns-priority': '10'
            },
            payload: {
              aps: {
                sound: 'default'
              }
            }
          }
        };

        let batchResponse;
        try {
          batchResponse = await messaging.sendEachForMulticast(message);
        } catch (transportErr) {
          const code = transportErr?.code || 'messaging/transport-error';
          lastErrorCodes.push(code);
          if (attempt < 3) {
            await sleep(attempt * 250);
            continue;
          }
          failedCount += pendingTokens.length;
          pendingTokens = [];
          break;
        }

        const retryTokens = [];
        const invalidTokens = [];
        const nonInvalidFailures = [];

        (batchResponse.responses || []).forEach((resp, idx) => {
          const targetToken = pendingTokens[idx];
          if (resp.success) {
            deliveredCount += 1;
          } else {
            const errCode = resp.error?.code || 'unknown';
            lastErrorCodes.push(errCode);
            if (PERMANENT_TOKEN_ERRORS.has(errCode)) {
              invalidTokens.push({ token: targetToken, code: errCode });
            } else if (TRANSIENT_ERROR_CODES.has(errCode) && attempt < 3) {
              retryTokens.push(targetToken);
            } else {
              failedCount += 1;
              nonInvalidFailures.push({ token: targetToken, code: errCode });
            }
          }
        });

        if (invalidTokens.length > 0) {
          const tokenList = invalidTokens.map((t) => t.token);
          removedTokens.push(...tokenList);
          await DeviceTokenModel.deleteMany({ user: uid, token: { $in: tokenList } });
        }

        if (nonInvalidFailures.length > 0) {
          await Promise.all(
            nonInvalidFailures.map((entry) =>
              DeviceTokenModel.updateOne(
                { user: uid, token: entry.token },
                { $inc: { failureCount: 1 }, $set: { lastErrorCode: entry.code } }
              )
            )
          );
        }

        pendingTokens = retryTokens;
        if (pendingTokens.length > 0 && attempt < 3) {
          await sleep(attempt * 250);
        }
      }
    }

    return {
      sent: deliveredCount > 0,
      configured: true,
      deliveredCount,
      failedCount,
      removedInvalidTokensCount: removedTokens.length,
      errorCodes: lastErrorCodes
    };
  };

  const notifyAchievementsUnlocked = async ({ userId, achievements = [] }) => {
    if (!Array.isArray(achievements) || achievements.length === 0) return [];
    const results = [];
    for (const achievement of achievements) {
      const title = String(achievement?.title || '').trim();
      if (!title) continue;
      const slug = title.toLowerCase().replace(/[^a-z0-9]+/g, '_');
      const res = await sendNotificationToUser({
        userId,
        eventType: 'achievement_unlocked',
        preferenceKey: 'achievementAlerts',
        dedupKey: `achievement_unlocked:${slug}`,
        title: 'Achievement Unlocked',
        body: `You unlocked "${title}" in GRIND-X.`,
        data: {
          type: 'achievement_unlocked',
          route: 'achievements',
          achievementTitle: title
        }
      });
      results.push(res);
    }
    return results;
  };

  const notifyStreakMilestone = async ({ userId, streak }) => {
    const count = Number(streak) || 0;
    if (!MILESTONE_STREAKS.has(count)) {
      return { sent: false, reason: 'not_a_milestone', deliveredCount: 0 };
    }
    return sendNotificationToUser({
      userId,
      eventType: 'streak_milestone',
      dedupKey: `streak_milestone:${count}`,
      title: 'Training Streak Milestone',
      body: `${count}-day streak achieved! Keep your momentum going.`,
      data: {
        type: 'streak_milestone',
        route: 'streak_logs',
        streak: String(count)
      }
    });
  };

  const notifyWorkoutCompleted = async ({ userId, workout, streakInfo = null, achievements = [] }) => {
    if (!workout || workout.completed === false || workout.status !== 'completed') {
      return null;
    }

    const durationMins = Math.max(0, Math.round(Number(workout.durationMinutes) || 0));
    const dedupSeed = workout.clientLocalId ? `local:${workout.clientLocalId}` : `id:${workout._id}`;
    // Keep lock-screen text privacy-safe: avoid exposing exact lift weights or private session details.
    const body = durationMins > 0
      ? `Great job! Your ${durationMins} min training session is saved.`
      : 'Great job! Your completed workout session is saved.';

    const workoutPush = await sendNotificationToUser({
      userId,
      eventType: 'workout_completed',
      dedupKey: `workout_completed:${dedupSeed}`,
      title: 'Workout Complete',
      body,
      data: {
        type: 'workout_completed',
        route: 'workout_details',
        workoutId: String(workout._id || ''),
        ...(workout.clientLocalId ? { clientLocalId: String(workout.clientLocalId) } : {})
      }
    });

    const milestonePush = streakInfo?.currentStreak
      ? await notifyStreakMilestone({ userId, streak: streakInfo.currentStreak })
      : null;

    const achievementPushes = await notifyAchievementsUnlocked({ userId, achievements });

    return {
      workoutPush,
      milestonePush,
      achievementPushes
    };
  };

  const notifyStepGoalReached = async ({ userId, dateKey, goalSteps }) => {
    if (!dateKey || !goalSteps) return null;
    return sendNotificationToUser({
      userId,
      eventType: 'cardio_milestone',
      dedupKey: `step_goal:${dateKey}`,
      title: 'Daily Step Goal Reached',
      body: `You hit your ${Math.round(Number(goalSteps)).toLocaleString('en-US')} daily step target.`,
      data: {
        type: 'cardio_milestone',
        route: 'cardio',
        dateKey: String(dateKey)
      }
    });
  };

  // Fan a social notification (chat, channel, feed) out to many users. Skips the
  // sender and anyone who paused push in their preferences.
  const sendSocialNotification = async ({
    recipientIds = null,
    excludeUserId = null,
    title,
    body,
    data = {}
  }) => {
    const messaging = getMessaging();
    if (!messaging) return { sent: false, reason: 'fcm_not_configured', deliveredCount: 0 };

    const tokenQuery = { isActive: true };
    if (Array.isArray(recipientIds)) {
      const ids = recipientIds.map(String).filter((id) => id && id !== String(excludeUserId));
      if (ids.length === 0) return { sent: false, reason: 'no_recipients', deliveredCount: 0 };
      tokenQuery.user = { $in: ids };
    } else if (excludeUserId) {
      tokenQuery.user = { $ne: String(excludeUserId) };
    }

    const tokenDocs = await DeviceTokenModel.find(tokenQuery).select('token user').limit(5000).lean();
    if (tokenDocs.length === 0) return { sent: false, reason: 'no_registered_devices', deliveredCount: 0 };

    const userIds = [...new Set(tokenDocs.map((d) => String(d.user)))];
    const muted = new Set(
      (await UserModel.find({ _id: { $in: userIds }, 'notifications.pushNotifications': false })
        .select('_id').lean()).map((u) => String(u._id))
    );
    const tokens = tokenDocs.filter((d) => !muted.has(String(d.user))).map((d) => d.token);
    if (tokens.length === 0) return { sent: false, reason: 'all_muted', deliveredCount: 0 };

    const sanitizedData = sanitizeDataMap({ ...data, route: 'chats' });
    let deliveredCount = 0;
    const invalid = [];
    for (const batch of chunkArray(tokens, 500)) {
      try {
        const res = await messaging.sendEachForMulticast({
          tokens: batch,
          notification: {
            title: String(title || 'GRIND-X').slice(0, 100),
            body: String(body || '').slice(0, 220)
          },
          data: sanitizedData,
          android: {
            priority: 'high',
            collapseKey: sanitizedData.room || undefined,
            notification: { channelId: ANDROID_NOTIFICATION_CHANNEL_ID, sound: 'default', tag: sanitizedData.room || undefined }
          },
          apns: { headers: { 'apns-priority': '10' }, payload: { aps: { sound: 'default' } } }
        });
        (res.responses || []).forEach((r, i) => {
          if (r.success) deliveredCount += 1;
          else if (PERMANENT_TOKEN_ERRORS.has(r.error?.code)) invalid.push(batch[i]);
        });
      } catch {
        // Transport failure: social pushes are best effort.
      }
    }
    if (invalid.length) await DeviceTokenModel.deleteMany({ token: { $in: invalid } });
    return { sent: deliveredCount > 0, deliveredCount };
  };

  return {
    registerDeviceToken,
    unregisterDeviceToken,
    getUserNotificationOverview,
    sendNotificationToUser,
    sendSocialNotification,
    notifyAchievementsUnlocked,
    notifyStreakMilestone,
    notifyWorkoutCompleted,
    notifyStepGoalReached
  };
};

const defaultService = createNotificationService();

export const registerDeviceToken = defaultService.registerDeviceToken;
export const unregisterDeviceToken = defaultService.unregisterDeviceToken;
export const getUserNotificationOverview = defaultService.getUserNotificationOverview;
export const sendNotificationToUser = defaultService.sendNotificationToUser;
export const sendSocialNotification = defaultService.sendSocialNotification;
export const notifyAchievementsUnlocked = defaultService.notifyAchievementsUnlocked;
export const notifyStreakMilestone = defaultService.notifyStreakMilestone;
export const notifyWorkoutCompleted = defaultService.notifyWorkoutCompleted;
export const notifyStepGoalReached = defaultService.notifyStepGoalReached;

import express from 'express';
import auth from '../middleware/auth.js';
import { getFirebaseAdminStatus } from '../services/firebaseAdmin.js';
import {
  getUserNotificationOverview,
  registerDeviceToken,
  sendNotificationToUser,
  unregisterDeviceToken
} from '../services/notificationService.js';

const router = express.Router();
router.use(auth);

const getUserId = (req) => (req.user._id || req.user.id).toString();

// GET /api/notifications/status - Authenticated push capability and registered device summary
router.get('/status', async (req, res) => {
  try {
    const uid = getUserId(req);
    const [firebaseStatus, overview] = await Promise.all([
      Promise.resolve(getFirebaseAdminStatus()),
      getUserNotificationOverview(uid)
    ]);

    res.json({
      success: true,
      firebase: firebaseStatus,
      notifications: overview.preferences,
      registeredDevicesCount: overview.registeredDevicesCount,
      devices: overview.devices
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: 'Unable to fetch notification status'
    });
  }
});

// POST /api/notifications/tokens - Register or refresh a device FCM token for req.user
router.post('/tokens', async (req, res) => {
  try {
    const uid = getUserId(req);
    const doc = await registerDeviceToken({
      userId: uid,
      token: req.body?.token,
      platform: req.body?.platform,
      deviceId: req.body?.deviceId,
      deviceName: req.body?.deviceName,
      appVersion: req.body?.appVersion
    });

    res.status(200).json({
      success: true,
      device: {
        id: String(doc._id),
        platform: doc.platform,
        deviceName: doc.deviceName || null,
        lastSeenAt: doc.lastSeenAt
      },
      message: 'Device token registered cleanly.'
    });
  } catch (error) {
    const status = error.statusCode || 500;
    res.status(status).json({
      success: false,
      message: status >= 500 ? 'Unable to register device token' : error.message
    });
  }
});

// DELETE /api/notifications/tokens - Unregister an FCM token strictly owned by req.user
router.delete('/tokens', async (req, res) => {
  try {
    const uid = getUserId(req);
    const token = req.body?.token || req.query?.token;
    const result = await unregisterDeviceToken({ userId: uid, token });

    if (!result.deleted) {
      return res.status(404).json({
        success: false,
        deleted: false,
        message: 'No matching token registered for this account.'
      });
    }

    res.json({
      success: true,
      deleted: true,
      message: 'Device token unregistered.'
    });
  } catch (error) {
    const status = error.statusCode || 500;
    res.status(status).json({
      success: false,
      message: status >= 500 ? 'Unable to remove device token' : error.message
    });
  }
});

// POST /api/notifications/test - Dispatch a test push strictly to req.user's active devices
router.post('/test', async (req, res) => {
  try {
    const uid = getUserId(req);
    const result = await sendNotificationToUser({
      userId: uid,
      eventType: 'test_push',
      title: 'GRIND-X Notifications Active',
      body: 'Your device is connected to push notifications.',
      data: {
        type: 'test_push',
        route: 'home'
      }
    });

    if (result.configured === false) {
      return res.status(503).json({
        success: false,
        configured: false,
        deliveredCount: 0,
        message: 'Firebase Admin SDK is not configured on the backend server.'
      });
    }

    if (result.reason === 'disabled_by_user') {
      return res.status(409).json({
        success: false,
        configured: true,
        deliveredCount: 0,
        message: 'Push notifications are currently disabled in your preferences.'
      });
    }

    if (result.reason === 'no_registered_devices') {
      return res.status(404).json({
        success: false,
        configured: true,
        deliveredCount: 0,
        message: 'No active FCM device token registered for your account yet.'
      });
    }

    return res.status(result.sent ? 200 : 502).json({
      success: result.sent,
      configured: true,
      deliveredCount: result.deliveredCount,
      failedCount: result.failedCount || 0,
      message: result.sent
        ? `Delivered to ${result.deliveredCount} registered device(s).`
        : 'Push dispatch attempted but delivery failed for registered token(s).'
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: 'Unable to dispatch test push notification'
    });
  }
});

export default router;

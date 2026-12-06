import mongoose from 'mongoose';

const deviceTokenSchema = new mongoose.Schema({
  user: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true,
    index: true
  },
  token: {
    type: String,
    required: true,
    trim: true
  },
  platform: {
    type: String,
    enum: ['android', 'ios', 'web', 'unknown'],
    default: 'unknown'
  },
  deviceId: {
    type: String,
    trim: true,
    maxlength: 160,
    default: null
  },
  deviceName: {
    type: String,
    trim: true,
    maxlength: 120,
    default: null
  },
  appVersion: {
    type: String,
    trim: true,
    maxlength: 40,
    default: null
  },
  isActive: {
    type: Boolean,
    default: true
  },
  lastSeenAt: {
    type: Date,
    default: Date.now
  },
  failureCount: {
    type: Number,
    default: 0
  },
  lastErrorCode: {
    type: String,
    default: null
  }
}, {
  timestamps: true
});

// Each device registration token maps uniquely to at most one active user owner at a time,
// ensuring account switches cleanly reassign ownership without duplicate cross-user delivery.
deviceTokenSchema.index({ token: 1 }, { unique: true });
deviceTokenSchema.index({ user: 1, isActive: 1 });
deviceTokenSchema.index({ user: 1, deviceId: 1 });

export default mongoose.model('DeviceToken', deviceTokenSchema);

import mongoose from 'mongoose';

const notificationDispatchSchema = new mongoose.Schema({
  user: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true,
    index: true
  },
  dedupKey: {
    type: String,
    required: true,
    trim: true,
    maxlength: 180
  },
  eventType: {
    type: String,
    enum: [
      'workout_completed',
      'achievement_unlocked',
      'streak_milestone',
      'cardio_milestone',
      'test_push'
    ],
    required: true
  },
  createdAt: {
    type: Date,
    default: Date.now,
    expires: '30d'
  }
}, {
  timestamps: false
});

notificationDispatchSchema.index({ user: 1, dedupKey: 1 }, { unique: true });

export default mongoose.model('NotificationDispatch', notificationDispatchSchema);

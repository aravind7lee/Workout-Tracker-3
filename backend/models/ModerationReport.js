import mongoose from 'mongoose';

const moderationReportSchema = new mongoose.Schema({
  reporter: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true,
    index: true
  },
  targetType: {
    type: String,
    enum: ['post', 'comment', 'chat_message', 'user'],
    required: true
  },
  targetId: {
    type: String,
    required: true,
    trim: true,
    maxlength: 120
  },
  targetUserId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    default: null
  },
  reason: {
    type: String,
    enum: ['harassment', 'hate_speech', 'spam', 'inappropriate', 'misinformation', 'other'],
    required: true
  },
  details: {
    type: String,
    trim: true,
    maxlength: 500,
    default: ''
  },
  status: {
    type: String,
    enum: ['pending', 'reviewed', 'resolved'],
    default: 'pending'
  }
}, {
  timestamps: true
});

moderationReportSchema.index({ reporter: 1, targetType: 1, targetId: 1 });

export default mongoose.model('ModerationReport', moderationReportSchema);

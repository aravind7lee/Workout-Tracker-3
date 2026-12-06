import mongoose from 'mongoose';

const chatMessageSchema = new mongoose.Schema({
  room: {
    type: String,
    required: true,
    trim: true,
    default: 'general',
    index: true
  },
  sender: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true
  },
  senderName: {
    type: String,
    trim: true
  },
  message: {
    type: String,
    required: true,
    trim: true,
    maxlength: 1500
  },
  messageType: {
    type: String,
    enum: ['text', 'workout', 'pr'],
    default: 'text'
  },
  attachment: {
    type: mongoose.Schema.Types.Mixed,
    default: null
  },
  clientMessageId: {
    type: String,
    trim: true,
    default: null
  }
}, { timestamps: true });

chatMessageSchema.index({ room: 1, createdAt: -1 });
chatMessageSchema.index({ sender: 1, room: 1, clientMessageId: 1 });

export default mongoose.model('ChatMessage', chatMessageSchema);

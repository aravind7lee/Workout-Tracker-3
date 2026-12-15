import mongoose from 'mongoose';

// One small piece of an account's data that has no table of its own (settings,
// water, templates, favourites...). Every device reads and writes the same row,
// and the newest change wins. A deleted row stays as a marker so the other
// devices learn about the deletion.
const UserDataSchema = new mongoose.Schema({
  user: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
  key: { type: String, required: true, maxlength: 120 },
  value: { type: mongoose.Schema.Types.Mixed, default: null },
  deleted: { type: Boolean, default: false },
  // Milliseconds of the change on the device that made it.
  updatedAtMs: { type: Number, required: true, default: 0 },
  device: { type: String, default: '', maxlength: 80 }
}, { timestamps: true, collection: 'userdata' });

UserDataSchema.index({ user: 1, key: 1 }, { unique: true });
UserDataSchema.index({ user: 1, updatedAtMs: 1 });

export default mongoose.model('UserData', UserDataSchema);

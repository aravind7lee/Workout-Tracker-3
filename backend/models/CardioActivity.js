import mongoose from 'mongoose';

const dailyStepLogSchema = new mongoose.Schema({
  user: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true,
    index: true
  },
  dateKey: {
    type: String,
    required: true,
    trim: true,
    match: /^\d{4}-\d{2}-\d{2}$/
  },
  measuredSteps: {
    type: Number,
    default: 0,
    min: 0,
    max: 250000
  },
  manualSteps: {
    type: Number,
    default: 0,
    min: 0,
    max: 250000
  },
  goalSteps: {
    type: Number,
    default: 8000,
    min: 1000,
    max: 100000
  },
  distanceKm: {
    type: Number,
    default: 0,
    min: 0
  },
  caloriesBurned: {
    type: Number,
    default: 0,
    min: 0
  },
  hourlyMeasuredSteps: { type: Map, of: Number, default: undefined },
  observedAt: Date,
  activeMinutes: {
    type: Number,
    default: 0,
    min: 0
  },
  source: {
    type: String,
    enum: ['device_sensor', 'manual', 'hybrid'],
    default: 'device_sensor'
  }
}, { timestamps: true });

dailyStepLogSchema.index({ user: 1, dateKey: 1 }, { unique: true });

const cardioSessionSchema = new mongoose.Schema({
  user: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true,
    index: true
  },
  clientLocalId: {
    type: String,
    trim: true,
    default: null
  },
  activityType: {
    type: String,
    required: true,
    trim: true,
    default: 'Running'
  },
  title: {
    type: String,
    required: true,
    trim: true,
    maxlength: 140
  },
  durationMinutes: {
    type: Number,
    required: true,
    min: 1,
    max: 1440
  },
  durationSeconds: { type: Number, min: 1, max: 86400 },
  startedAt: Date,
  distanceKm: {
    type: Number,
    default: 0,
    min: 0
  },
  distanceSource: {
    type: String,
    enum: ['none', 'gps_measured', 'manual', 'step_estimate'],
    default: 'none'
  },
  routePoints: [
    {
      _id: false,
      lat: { type: Number, required: true },
      lng: { type: Number, required: true },
      startsSegment: Boolean,
      endsLap: Boolean,
      timestamp: Date,
      altitudeMeters: Number,
      cumulativeMeters: Number,
      movingSeconds: Number
    }
  ],
  calories: {
    type: Number,
    default: 0,
    min: 0
  },
  avgHeartRate: {
    type: Number,
    default: null,
    min: 30,
    max: 250
  },
  steps: {
    type: Number,
    default: 0,
    min: 0
  },
  intensity: {
    type: String,
    enum: ['Low', 'Moderate', 'Vigorous', 'Intervals'],
    default: 'Moderate'
  },
  source: {
    type: String,
    enum: ['measured_timer', 'manual'],
    default: 'manual'
  },
  notes: {
    type: String,
    trim: true,
    maxlength: 500,
    default: ''
  },
  completedAt: {
    type: Date,
    default: Date.now
  }
}, { timestamps: true });

cardioSessionSchema.index({ user: 1, completedAt: -1 });
cardioSessionSchema.index({ user: 1, clientLocalId: 1 });

export const DailyStepLog = mongoose.model('DailyStepLog', dailyStepLogSchema);
export const CardioSession = mongoose.model('CardioSession', cardioSessionSchema);

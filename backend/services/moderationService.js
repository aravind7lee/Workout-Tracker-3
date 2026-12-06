import mongoose from 'mongoose';
import ModerationReport from '../models/ModerationReport.js';
import User from '../models/User.js';

export const VALID_TARGET_TYPES = new Set(['post', 'comment', 'chat_message', 'user']);
export const VALID_REPORT_REASONS = new Set([
  'harassment',
  'hate_speech',
  'spam',
  'inappropriate',
  'misinformation',
  'other'
]);

const OBJECTIONABLE_PATTERNS = [
  /\b(kys|kill\s+yourself|go\s+die)\b/i,
  /\b(nigg(?:er|a)|fagg?ot|kike|chink|spic|wetback|retard(?:ed)?)\b/i,
  /\b(rape\s+(?:you|her|him)|csam|child\s*porn)\b/i
];

/**
 * Check whether user-submitted text contains severe hate speech, slurs,
 * or self-harm/harassment threats that violate GRIND-X Community Guidelines.
 */
export function containsObjectionableContent(text) {
  if (typeof text !== 'string') return false;
  const normalized = text.trim();
  if (!normalized) return false;
  return OBJECTIONABLE_PATTERNS.some((pattern) => pattern.test(normalized));
}

function createServiceError(message, statusCode = 400) {
  const error = new Error(message);
  error.statusCode = statusCode;
  return error;
}

/**
 * Persist a user-submitted content or user abuse report for moderation review.
 */
export async function createModerationReport({
  reporterId,
  targetType,
  targetId,
  targetUserId = null,
  reason,
  details = '',
  ModerationReportModel = ModerationReport
}) {
  if (!reporterId) {
    throw createServiceError('Authenticated user is required.', 401);
  }
  const normalizedType = typeof targetType === 'string' ? targetType.trim() : '';
  if (!VALID_TARGET_TYPES.has(normalizedType)) {
    throw createServiceError('Invalid moderation target type.', 400);
  }
  const normalizedTargetId = typeof targetId === 'string' ? targetId.trim() : '';
  if (!normalizedTargetId) {
    throw createServiceError('targetId is required.', 400);
  }
  const normalizedReason = typeof reason === 'string' ? reason.trim() : '';
  if (!VALID_REPORT_REASONS.has(normalizedReason)) {
    throw createServiceError('Invalid moderation report reason.', 400);
  }
  const cleanDetails = typeof details === 'string' ? details.trim().slice(0, 500) : '';
  const validTargetUserId =
    targetUserId && mongoose.Types.ObjectId.isValid(String(targetUserId))
      ? String(targetUserId)
      : null;

  return ModerationReportModel.findOneAndUpdate(
    {
      reporter: reporterId,
      targetType: normalizedType,
      targetId: normalizedTargetId
    },
    {
      $set: {
        targetUserId: validTargetUserId,
        reason: normalizedReason,
        details: cleanDetails,
        status: 'pending'
      }
    },
    {
      upsert: true,
      new: true,
      setDefaultsOnInsert: true
    }
  );
}

/**
 * Add another user to the viewer's personal block list so their UGC is hidden.
 */
export async function blockUserForViewer({
  viewerId,
  targetUserId,
  UserModel = User
}) {
  if (!viewerId) {
    throw createServiceError('Authenticated user is required.', 401);
  }
  const cleanTarget = typeof targetUserId === 'string' ? targetUserId.trim() : '';
  if (!mongoose.Types.ObjectId.isValid(cleanTarget)) {
    throw createServiceError('A valid userId to block is required.', 400);
  }
  if (String(viewerId) === cleanTarget) {
    throw createServiceError('You cannot block your own account.', 400);
  }
  const updated = await UserModel.findByIdAndUpdate(
    viewerId,
    { $addToSet: { blockedUsers: cleanTarget } },
    { new: true, select: 'blockedUsers' }
  );
  if (!updated) {
    throw createServiceError('User account not found.', 404);
  }
  return (updated.blockedUsers || []).map((id) => String(id));
}

/**
 * Remove a user from the viewer's personal block list.
 */
export async function unblockUserForViewer({
  viewerId,
  targetUserId,
  UserModel = User
}) {
  if (!viewerId) {
    throw createServiceError('Authenticated user is required.', 401);
  }
  const cleanTarget = typeof targetUserId === 'string' ? targetUserId.trim() : '';
  if (!mongoose.Types.ObjectId.isValid(cleanTarget)) {
    throw createServiceError('A valid userId is required.', 400);
  }
  const updated = await UserModel.findByIdAndUpdate(
    viewerId,
    { $pull: { blockedUsers: cleanTarget } },
    { new: true, select: 'blockedUsers' }
  );
  if (!updated) {
    throw createServiceError('User account not found.', 404);
  }
  return (updated.blockedUsers || []).map((id) => String(id));
}

/**
 * Return string user IDs currently blocked by the viewer.
 */
export async function getBlockedUserIds({ viewerId, UserModel = User }) {
  if (!viewerId) return [];
  const doc = await UserModel.findById(viewerId).select('blockedUsers');
  return (doc?.blockedUsers || []).map((id) => String(id));
}

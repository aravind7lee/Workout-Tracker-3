import '../widgets/glass.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';

/// Optional hosted URLs injected via `--dart-define` for Play / App Store Console parity.
const String kPrivacyPolicyUrl = String.fromEnvironment('PRIVACY_POLICY_URL');
const String kAccountDeletionUrl =
    String.fromEnvironment('ACCOUNT_DELETION_URL');
const String kSupportEmail = String.fromEnvironment('SUPPORT_EMAIL');

Future<void> _launchOptionalUrl(BuildContext context, String rawUrl) async {
  final uri = Uri.tryParse(rawUrl.trim());
  if (uri == null || !uri.hasScheme) return;
  final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!launched && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      GrindMessage(content: Text('Could not open $rawUrl')),
    );
  }
}

/// Shows password-confirmed permanent account deletion (Cloud) or full local wipe (Guest).
Future<bool> showDeleteAccountDialog(
  BuildContext context,
  AppState state,
) async {
  final isCloud = state.isCloudUser;
  final pwdController = TextEditingController();
  bool obscure = true;
  bool deleting = false;
  String? errorMsg;

  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: !deleting,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        Future<void> submit() async {
          if (deleting) return;
          if (isCloud && pwdController.text.trim().isEmpty) {
            setDialogState(() {
              errorMsg = 'Enter your current password to confirm.';
            });
            return;
          }
          setDialogState(() {
            deleting = true;
            errorMsg = null;
          });
          try {
            if (isCloud) {
              await state.deleteCloudAccount(pwdController.text);
            } else {
              await state.deleteLocalGuestData();
            }
            if (ctx.mounted) {
              Navigator.of(ctx).pop(true);
            }
          } catch (e) {
            setDialogState(() {
              deleting = false;
              errorMsg = e.toString().replaceFirst('Exception: ', '');
            });
          }
        }

        return GlassAlert(
          title: Text(
            isCloud
                ? 'Delete Account Permanently?'
                : 'Erase Guest Profile & Data?',
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isCloud
                      ? 'This permanently deletes your GRIND-X account, workouts, training plans, nutrition logs, body metrics, cardio & step history, community posts, chat messages, and push notification tokens from our servers and this device. This action cannot be undone.'
                      : 'This erases your local guest profile and all offline workouts, meals, metrics, cardio logs, voice notes, and community caches stored on this device. This action cannot be undone.',
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.4,
                    color: GrindColors.mutedOf(ctx),
                  ),
                ),
                if (isCloud) ...[
                  const SizedBox(height: 14),
                  TextField(
                    controller: pwdController,
                    obscureText: obscure,
                    enabled: !deleting,
                    onSubmitted: (_) => submit(),
                    decoration: InputDecoration(
                      labelText: 'Confirm Current Password',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setDialogState(() => obscure = !obscure),
                        icon: Icon(
                          obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                ],
                if (errorMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorMsg!,
                    style: const TextStyle(
                      color: GrindColors.red,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: deleting ? null : () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: GrindColors.red),
              onPressed: deleting ? null : submit,
              child: deleting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      isCloud ? 'Delete Permanently' : 'Erase All Data',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
            ),
          ],
        );
      },
    ),
  );

  pwdController.dispose();
  return result == true;
}

/// Shows an Apple App Store Guideline 1.2 compliant report dialog with optional block.
Future<void> showReportContentDialog(
  BuildContext context, {
  required AppState state,
  required String targetType,
  required String targetId,
  required String targetAuthorId,
  required String targetAuthorName,
  required String contentPreview,
}) async {
  const reasons = [
    ('harassment', 'Harassment or Bullying'),
    ('hate_speech', 'Hate Speech or Slurs'),
    ('spam', 'Spam or Scam'),
    ('inappropriate', 'Explicit or Unsafe Content'),
    ('misinformation', 'Dangerous Fitness / Medical Claim'),
    ('other', 'Other Community Violation'),
  ];

  String selectedReason = reasons.first.$1;
  bool alsoBlock = false;
  bool submitting = false;
  final detailsCtrl = TextEditingController();

  await showDialog<void>(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        Future<void> submitReport() async {
          if (submitting) return;
          setDialogState(() => submitting = true);
          try {
            await state.reportCommunityContent(
              targetType: targetType,
              targetId: targetId,
              targetUserId: targetAuthorId.isEmpty ? null : targetAuthorId,
              reason: selectedReason,
              details: detailsCtrl.text.trim(),
            );
            if (alsoBlock && targetAuthorId.isNotEmpty) {
              await state.blockUser(targetAuthorId);
            }
            if (!ctx.mounted) return;
            Navigator.of(ctx).pop();
            ScaffoldMessenger.of(context).showSnackBar(
              GrindMessage(
                content: Text(
                  alsoBlock
                      ? 'Report submitted and $targetAuthorName blocked.'
                      : 'Report submitted for safety review.',
                ),
              ),
            );
          } catch (e) {
            setDialogState(() => submitting = false);
            if (!ctx.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              GrindMessage(
                content: Text(e.toString().replaceFirst('Exception: ', '')),
              ),
            );
          }
        }

        return GlassAlert(
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          title: const Text(
            'Report Objectionable Content',
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Author: $targetAuthorName',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                if (contentPreview.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: GrindColors.cardOf(ctx),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: GrindColors.borderOf(ctx)),
                    ),
                    child: Text(
                      contentPreview.trim(),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: GrindColors.mutedOf(ctx),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: selectedReason,
                  decoration: const InputDecoration(labelText: 'Reason'),
                  items: reasons
                      .map(
                        (r) => DropdownMenuItem<String>(
                          value: r.$1,
                          child: Text(r.$2,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13.5)),
                        ),
                      )
                      .toList(),
                  onChanged: submitting
                      ? null
                      : (v) {
                          if (v != null) {
                            setDialogState(() => selectedReason = v);
                          }
                        },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: detailsCtrl,
                  enabled: !submitting,
                  maxLines: 2,
                  maxLength: 250,
                  decoration: const InputDecoration(
                    labelText: 'Additional details (optional)',
                  ),
                ),
                if (targetAuthorId.isNotEmpty)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: alsoBlock,
                    onChanged: submitting
                        ? null
                        : (v) => setDialogState(() => alsoBlock = v ?? false),
                    title: Text(
                      'Also block $targetAuthorName',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: const Text(
                      'Hides their posts and chat messages immediately.',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(),
              onPressed: submitting ? null : submitReport,
              child: submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Submit Report',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
            ),
          ],
        );
      },
    ),
  );

  detailsCtrl.dispose();
}

Future<void> confirmBlockUserDialog(
  BuildContext context, {
  required AppState state,
  required String userId,
  required String userName,
}) async {
  if (userId.trim().isEmpty) return;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => GlassAlert(
      title: Text(
        'Block $userName?',
        style: const TextStyle(fontWeight: FontWeight.w900),
      ),
      content: const Text(
        'All posts, comments, and chat messages from this user will be removed from your feed and rooms immediately. You can manage blocked athletes in Settings.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: GrindColors.red),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text(
            'Block Athlete',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    ),
  );

  if (confirmed == true) {
    await state.blockUser(userId);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        GrindMessage(content: Text('$userName has been blocked.')),
      );
    }
  }
}

/// Displays Privacy Policy summary, Data Safety inventory, Community Guidelines (EULA),
/// Medical/Health Disclaimer, Blocked Athletes manager, and Delete Account access.
class PrivacyLegalScreen extends StatelessWidget {
  const PrivacyLegalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final blockedIds = state.blockedUserIds.toList();
    final gutter = GrindLayout.gutter(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Privacy, Safety & Legal')),
      body: GrindPageContainer(
        child: ListView(
          padding: EdgeInsets.fromLTRB(gutter, 14, gutter, 28),
          children: [
            GrindSurfaceCard(
              padding: const EdgeInsets.all(16),
              accentBorderColor: GrindColors.neutralMark.withValues(alpha: 0.4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.health_and_safety_outlined,
                        color: GrindColors.neutralMark,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'HEALTH & FITNESS DISCLAIMER',
                          style:
                              GrindText.eyebrow(GrindColors.mutedOf(context)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'GRIND-X provides workout planning, step tracking, cardio logging, and macronutrient estimation strictly for general fitness and informational purposes. It is not a medical device and does not diagnose, treat, cure, or prevent any disease. Consult a qualified physician before beginning an exercise or nutrition program.',
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: GrindColors.mutedOf(context),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            GrindSurfaceCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'PRIVACY & DATA INVENTORY',
                    style: GrindText.eyebrow(GrindColors.mutedOf(context)),
                  ),
                  const SizedBox(height: 10),
                  const _PolicyRow(
                    title: 'Account & Profile',
                    body:
                        'Name, email address, and optional profile photo used for sign-in and your profile.',
                  ),
                  const _PolicyRow(
                    title: 'Training, Nutrition & Metrics',
                    body:
                        'Workouts, custom splits, meals, body weight/measurements, step logs, and cardio sessions saved on your device and associated with your account when signed in.',
                  ),
                  const _PolicyRow(
                    title: 'Motion & Location Permissions',
                    body:
                        'Motion access counts steps during a recording you start. Outdoor GPS records your route during an active activity, including while the screen is locked where supported. Pausing or finishing stops location collection. The map loads tiles for the visible area from OpenStreetMap.',
                  ),
                  const _PolicyRow(
                    title: 'Camera and barcode lookup',
                    body:
                        'The camera reads packaged food barcodes. The lookup sends the barcode and a generic GrindX app identifier to Open Food Facts. Camera images and account details stay on your device during the lookup.',
                  ),
                  const _PolicyRow(
                    title: 'PR Time Capsule',
                    body:
                        'Microphone access is used when you record a voice note. The audio stays in the app on this device and is excluded from sync and export. Delete individual capsules or erase them with your app data.',
                  ),
                  const _PolicyRow(
                    title: 'Workout display',
                    body:
                        'An active workout’s exercise, set and rest timer can appear on your lock screen. The optional Home screen widget shows the scheduled routine. Phone tilt animates trained muscle diagrams without storing motion samples.',
                  ),
                  const _PolicyRow(
                    title: 'Push Notifications & Zero Ad Tracking',
                    body:
                        'Firebase Cloud Messaging tokens are scoped to your authenticated user account for workout and milestone notifications. GRIND-X includes zero third-party ad SDKs and does not track users across apps or websites.',
                  ),
                  if (kPrivacyPolicyUrl.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _launchOptionalUrl(context, kPrivacyPolicyUrl),
                        icon: const Icon(Icons.open_in_new_rounded, size: 17),
                        label: const Text('Open Full Hosted Privacy Policy'),
                      ),
                    ),
                  ],
                  if (kSupportEmail.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Privacy & Safety Contact: $kSupportEmail',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: GrindColors.mutedOf(context),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            GrindSurfaceCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'COMMUNITY GUIDELINES & MODERATION (EULA)',
                    style: GrindText.eyebrow(GrindColors.mutedOf(context)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'There is zero tolerance for harassment, hate speech, threats, spam, or unsafe/explicit content in Community Posts, Comments, or Chat Rooms. Use the menu on any post, comment, or chat message to report violations or block an athlete immediately.',
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: GrindColors.mutedOf(context),
                    ),
                  ),
                  if (blockedIds.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Divider(height: 1, color: GrindColors.borderOf(context)),
                    const SizedBox(height: 10),
                    Text(
                      'Blocked Athletes (${blockedIds.length})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...blockedIds.map(
                      (id) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.block_rounded, size: 18),
                        title: Text(
                          'User ${id.length > 8 ? id.substring(id.length - 8) : id}',
                          style: const TextStyle(fontSize: 13),
                        ),
                        trailing: TextButton(
                          onPressed: () => state.unblockUser(id),
                          child: const Text('Unblock'),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (state.isLoggedIn) ...[
              const SizedBox(height: 12),
              GrindSurfaceCard(
                padding: const EdgeInsets.all(16),
                accentBorderColor: GrindColors.red.withValues(alpha: 0.4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ACCOUNT & DATA DELETION',
                      style: GrindText.eyebrow(GrindColors.red),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      state.isCloudUser
                          ? 'Delete your account and all workouts, nutrition logs, cardio sessions, chat messages, posts, and device tokens permanently.'
                          : 'Erase all local guest training, nutrition, and cardio data stored on this device.',
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.4,
                        color: GrindColors.mutedOf(context),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: GrindColors.red,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () async {
                          final deleted =
                              await showDeleteAccountDialog(context, state);
                          if (deleted && context.mounted) {
                            Navigator.of(context)
                                .popUntil((route) => route.isFirst);
                          }
                        },
                        icon:
                            const Icon(Icons.delete_forever_rounded, size: 19),
                        label: Text(
                          state.isCloudUser
                              ? 'Delete Account & All Data'
                              : 'Erase Guest Profile & Local Data',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    if (kAccountDeletionUrl.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: TextButton.icon(
                          onPressed: () =>
                              _launchOptionalUrl(context, kAccountDeletionUrl),
                          icon: const Icon(Icons.link_rounded, size: 17),
                          label: const Text('Web Account Deletion Portal'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PolicyRow extends StatelessWidget {
  const _PolicyRow({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
          ),
          const SizedBox(height: 2),
          Text(
            body,
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: GrindColors.mutedOf(context),
            ),
          ),
        ],
      ),
    );
  }
}

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import 'fitness_hub_screens.dart';
import 'onboarding_screen.dart';
import 'privacy_legal_screen.dart';
import 'profile_settings_screen.dart';
import 'workouts_history_details_screen.dart';

class MyProfileScreen extends StatefulWidget {
  const MyProfileScreen({super.key, this.onOpenMenu});

  final VoidCallback? onOpenMenu;

  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends State<MyProfileScreen> {
  final ImagePicker _picker = ImagePicker();
  final GlobalKey<FormState> _editFormKey = GlobalKey<FormState>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _locationCtrl;

  bool _editingInfo = false;
  bool _savingInfo = false;
  bool _uploadingPhoto = false;
  bool _refreshing = false;
  DateTime? _lastSyncAt;

  @override
  void initState() {
    super.initState();
    final user = context.read<AppState>().currentUser;
    _nameCtrl = TextEditingController(text: user?.name ?? 'Gym Athlete');
    _emailCtrl = TextEditingController(text: user?.email ?? '');
    _phoneCtrl = TextEditingController(text: user?.phone ?? '');
    _locationCtrl = TextEditingController(text: user?.location ?? '');
    _lastSyncAt = DateTime.now();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  void _syncControllersFromUser(UserProfile? user) {
    _nameCtrl.text = user?.name ?? 'Gym Athlete';
    _emailCtrl.text = user?.email ?? '';
    _phoneCtrl.text = user?.phone ?? '';
    _locationCtrl.text = user?.location ?? '';
  }

  Future<void> _refreshProfile(AppState state) async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      if (state.isCloudUser && state.isOnline) {
        await state.refreshAndSyncAll();
      }
      if (!mounted) return;
      _syncControllersFromUser(state.currentUser);
      setState(() => _lastSyncAt = DateTime.now());
      _showSnack(
        state.isCloudUser && state.isOnline
            ? 'Profile synced with Cloud'
            : 'Loaded latest offline SQLite data',
      );
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _pickAndCropPhoto(AppState state, ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1800,
        maxHeight: 1800,
        imageQuality: 92,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;

      final croppedBytes = await Navigator.of(context).push<Uint8List>(
        MaterialPageRoute<Uint8List>(
          fullscreenDialog: true,
          builder: (_) => ProfilePhotoCropperScreen(imageBytes: bytes),
        ),
      );
      if (croppedBytes == null || !mounted) return;

      setState(() => _uploadingPhoto = true);
      final res = await state.updateProfilePhotoBytes(croppedBytes);
      if (!mounted) return;
      setState(() {
        _uploadingPhoto = false;
        _lastSyncAt = DateTime.now();
      });
      _showSnack(
        res.syncedCloud
            ? 'Profile photo cropped & synced to Cloudinary!'
            : 'Profile photo saved locally (auto-syncs when online).',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _uploadingPhoto = false);
      _showSnack('Could not update photo: $e');
    }
  }

  Future<void> _showPhotoActionSheet(AppState state) async {
    final hasPhoto = (state.currentUser?.profileImage ?? '').trim().isNotEmpty;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: Theme.of(ctx).brightness == Brightness.dark
                          ? GrindColors.darkBorderBright
                          : GrindColors.lightBorder,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Profile Photo',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pick a photo and crop it just like WhatsApp before uploading.',
                  style: TextStyle(fontSize: 12, color: _muted(ctx)),
                ),
                const SizedBox(height: 12),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: GrindColors.red.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.photo_library_rounded,
                        color: GrindColors.red),
                  ),
                  title: const Text('Choose from Gallery',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: const Text('Crop & upload to Cloudinary'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    unawaited(_pickAndCropPhoto(state, ImageSource.gallery));
                  },
                ),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: GrindColors.blue.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.camera_alt_rounded,
                        color: GrindColors.blue),
                  ),
                  title: const Text('Take Photo with Camera',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: const Text('Capture, crop circle & sync'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    unawaited(_pickAndCropPhoto(state, ImageSource.camera));
                  },
                ),
                if (hasPhoto)
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: GrindColors.amber.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.delete_outline_rounded,
                          color: GrindColors.amber),
                    ),
                    title: const Text('Remove Photo',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                    onTap: () async {
                      Navigator.of(ctx).pop();
                      await state.removeProfilePhoto();
                      if (mounted) _showSnack('Profile photo removed');
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openFullScreenPhoto(BuildContext context, AppState state) {
    final user = state.currentUser;
    if (user == null || (user.profileImage ?? '').trim().isEmpty) {
      unawaited(_showPhotoActionSheet(state));
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _FullScreenProfilePhotoPage(
          user: user,
          onChangePhoto: () {
            Navigator.of(context).pop();
            unawaited(_showPhotoActionSheet(state));
          },
        ),
      ),
    );
  }

  Future<void> _saveProfileInfo(AppState state) async {
    if (!(_editFormKey.currentState?.validate() ?? false)) return;
    setState(() => _savingInfo = true);
    try {
      final base = state.currentUser ?? UserProfile.offlineGuest();
      final updated = base.copyWith(
        name: _nameCtrl.text.trim(),
        email: _emailCtrl.text.trim().isEmpty
            ? base.email
            : _emailCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        location: _locationCtrl.text.trim(),
      );
      await state.updateUserProfile(updated);
      if (!mounted) return;
      setState(() {
        _editingInfo = false;
        _lastSyncAt = DateTime.now();
      });
      _showSnack(
        state.isCloudUser && state.isOnline
            ? 'Profile updated & synced!'
            : 'Profile updated offline!',
      );
    } finally {
      if (mounted) setState(() => _savingInfo = false);
    }
  }

  Future<void> _openLogBodyMetricsSheet(AppState state) async {
    final latestWeight = state.bodyMetrics.isNotEmpty
        ? state.bodyMetrics.first.weight
        : (state.currentUser?.currentWeightKg ?? 70.0);
    double weightVal = latestWeight;
    final weightCtrl = TextEditingController(text: _fmtNum(weightVal));
    final bfCtrl = TextEditingController(
      text: state.currentUser?.bodyFatPercentage != null
          ? _fmtNum(state.currentUser!.bodyFatPercentage!)
          : '',
    );
    final notesCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final inset = MediaQuery.of(ctx).viewInsets.bottom;
            void adjust(double delta) {
              final cur = double.tryParse(weightCtrl.text.trim()) ?? weightVal;
              final next = (cur + delta).clamp(20.0, 350.0);
              weightVal = double.parse(next.toStringAsFixed(1));
              setSheetState(() => weightCtrl.text = _fmtNum(weightVal));
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 20 + inset),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 42,
                          height: 4.5,
                          decoration: BoxDecoration(
                            color: Theme.of(ctx).brightness == Brightness.dark
                                ? GrindColors.darkBorderBright
                                : GrindColors.lightBorder,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'PROGRESS CHECK-IN',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.1,
                          color: GrindColors.red,
                        ),
                      ),
                      const Text(
                        'Log body metrics',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'WEIGHT (KG)',
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          IconButton.outlined(
                            onPressed: () => adjust(-0.5),
                            icon: const Icon(Icons.remove_rounded),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: weightCtrl,
                              textAlign: TextAlign.center,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              style: const TextStyle(
                                  fontSize: 22, fontWeight: FontWeight.w900),
                              validator: (v) {
                                final n = double.tryParse((v ?? '').trim());
                                if (n == null || n < 20 || n > 350) {
                                  return '20 - 350 kg';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.outlined(
                            onPressed: () => adjust(0.5),
                            icon: const Icon(Icons.add_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: bfCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Body fat % (optional)',
                          hintText: 'e.g. 15.5',
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return null;
                          final n = double.tryParse(v.trim());
                          if (n == null || n < 2 || n > 70) return '2 - 70%';
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: notesCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Notes (optional)',
                          hintText: 'Morning fasted weigh-in...',
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: GrindColors.red,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: saving
                              ? null
                              : () async {
                                  if (!(formKey.currentState?.validate() ??
                                      false)) {
                                    return;
                                  }
                                  setSheetState(() => saving = true);
                                  final w =
                                      double.parse(weightCtrl.text.trim());
                                  final bf = bfCtrl.text.trim().isEmpty
                                      ? null
                                      : double.parse(bfCtrl.text.trim());
                                  await state.logBodyMetric(
                                    BodyMetricRecord(
                                      localId:
                                          'bm-${DateTime.now().millisecondsSinceEpoch}',
                                      weight: w,
                                      bodyFatPercentage: bf,
                                      notes: notesCtrl.text.trim(),
                                      date: DateTime.now(),
                                    ),
                                  );
                                  final curUser = state.currentUser;
                                  if (curUser != null) {
                                    await state.updateUserProfile(
                                      curUser.copyWith(
                                        currentWeightKg: w,
                                        bodyFatPercentage:
                                            bf ?? curUser.bodyFatPercentage,
                                      ),
                                    );
                                  }
                                  if (!ctx.mounted) return;
                                  Navigator.of(ctx).pop();
                                  _showSnack('Logged ${_fmtNum(w)} kg');
                                },
                          icon: saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.check_circle_outline_rounded,
                                  size: 18),
                          label: const Text(
                            'Save measurement',
                            style: TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    weightCtrl.dispose();
    bfCtrl.dispose();
    notesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final user = state.currentUser;
    final isOnline = state.isCloudUser && state.isOnline;
    final muted = _muted(context);
    final border = _border(context);

    final latestMetric =
        state.bodyMetrics.isNotEmpty ? state.bodyMetrics.first : null;
    final weightForBmi = latestMetric?.weight ?? user?.currentWeightKg;
    final heightCm = user?.heightCm;
    final bmiVal = (weightForBmi != null && heightCm != null && heightCm > 0)
        ? weightForBmi / math.pow(heightCm / 100.0, 2)
        : null;

    final syncTime = _lastSyncAt ?? DateTime.now();
    final syncLabel =
        '${syncTime.hour.toString().padLeft(2, '0')}:${syncTime.minute.toString().padLeft(2, '0')}';

    final memberSince = user?.createdAt != null
        ? '${user!.createdAt!.day.toString().padLeft(2, '0')}/${user.createdAt!.month.toString().padLeft(2, '0')}/${user.createdAt!.year}'
        : (user?.isOfflineGuest == true
            ? 'Offline Device Profile'
            : 'Active Member');

    final unlockedCount = state.achievements.where((a) => a.unlocked).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          if (widget.onOpenMenu != null)
            IconButton(
              onPressed: widget.onOpenMenu,
              tooltip: 'More',
              icon: const Icon(Icons.more_horiz_rounded),
            ),
          IconButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => AppSettingsScreen(
                  onOpenOnboarding: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const OnboardingScreen()),
                  ),
                ),
              ),
            ),
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: GrindColors.red,
        onRefresh: () => _refreshProfile(state),
        child: GrindPageContainer(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              GrindLayout.gutter(context),
              12,
              GrindLayout.gutter(context),
              32,
            ),
            children: [
              Row(
                children: [
                  Semantics(
                    label: 'View profile photo',
                    button: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(36),
                      onTap: _uploadingPhoto
                          ? null
                          : () => _openFullScreenPhoto(context, state),
                      child: GrindUserAvatar(user: user, radius: 33),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user?.name ?? 'Gym Athlete',
                            style: GrindText.pageTitle(context)),
                        const SizedBox(height: 3),
                        Text(memberSince, style: GrindText.caption(context)),
                        TextButton(
                          onPressed: _uploadingPhoto
                              ? null
                              : () => _showPhotoActionSheet(state),
                          child: Text(_uploadingPhoto
                              ? 'Uploading photo…'
                              : 'Change photo'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (final metric in [
                    ('Workouts', state.totalWorkouts),
                    ('Records', state.personalRecords.length),
                    ('Day streak', state.currentStreakDays),
                  ]) ...[
                    if (metric.$1 != 'Workouts') const SizedBox(width: 7),
                    Expanded(
                      child: GrindSurfaceCard(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(metric.$1, style: GrindText.caption(context)),
                            const SizedBox(height: 4),
                            Text('${metric.$2}',
                                style: GrindText.metric(context, size: 19)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              // PROFILE INFO CARD (View + Inline Edit)
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: GrindColors.amber,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.edit_note_rounded, size: 20),
                          const SizedBox(width: 6),
                          const Expanded(
                            child: Text(
                              'PROFILE INFO',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          if (!_editingInfo)
                            FilledButton.icon(
                              onPressed: () {
                                _syncControllersFromUser(user);
                                setState(() => _editingInfo = true);
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: GrindColors.redDark,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 8),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(999)),
                              ),
                              icon: const Icon(Icons.edit_rounded, size: 15),
                              label: const Text('EDIT',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (_editingInfo)
                        Form(
                          key: _editFormKey,
                          child: Column(
                            children: [
                              TextFormField(
                                controller: _nameCtrl,
                                decoration: const InputDecoration(
                                    labelText: 'Full Name'),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'Full Name required'
                                        : null,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _emailCtrl,
                                keyboardType: TextInputType.emailAddress,
                                decoration: const InputDecoration(
                                    labelText: 'Email Address'),
                                validator: (v) {
                                  final t = (v ?? '').trim();
                                  if (t.isEmpty || !t.contains('@')) {
                                    return 'Valid email required';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _phoneCtrl,
                                keyboardType: TextInputType.phone,
                                decoration: const InputDecoration(
                                    labelText: 'Phone (optional)'),
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _locationCtrl,
                                decoration: const InputDecoration(
                                    labelText:
                                        'Location / Home Gym (optional)'),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: _savingInfo
                                          ? null
                                          : () {
                                              _syncControllersFromUser(user);
                                              setState(
                                                  () => _editingInfo = false);
                                            },
                                      child: const Text('CANCEL',
                                          style: TextStyle(
                                              fontWeight: FontWeight.w800)),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: FilledButton.icon(
                                      onPressed: _savingInfo
                                          ? null
                                          : () => _saveProfileInfo(state),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: GrindColors.emerald,
                                        foregroundColor: Colors.white,
                                      ),
                                      icon: _savingInfo
                                          ? const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: Colors.white),
                                            )
                                          : const Icon(Icons.save_rounded,
                                              size: 17),
                                      label: const Text('SAVE',
                                          style: TextStyle(
                                              fontWeight: FontWeight.w800)),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        )
                      else ...[
                        _ProfileInfoField(
                            label: 'Full Name',
                            value: user?.name ?? 'Not set',
                            muted: muted),
                        _ProfileInfoField(
                            label: 'Email Address',
                            value: user?.email ?? 'Not set',
                            muted: muted),
                        if ((user?.phone ?? '').trim().isNotEmpty)
                          _ProfileInfoField(
                              label: 'Phone', value: user!.phone, muted: muted),
                        if ((user?.location ?? '').trim().isNotEmpty)
                          _ProfileInfoField(
                              label: 'Location',
                              value: user!.location,
                              muted: muted),
                        _ProfileInfoField(
                            label: 'Member Since',
                            value: memberSince,
                            muted: muted),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Account Status',
                                style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: muted),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: isOnline
                                          ? GrindColors.red
                                          : GrindColors.amber,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: Text(
                                      isOnline
                                          ? 'Active • Real-time Sync'
                                          : 'Active • Offline SQLite Mode',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: isOnline
                                            ? GrindColors.red
                                            : GrindColors.amber,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Text(
                          'Data Storage',
                          style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: muted),
                        ),
                        const SizedBox(height: 4),
                        const Row(
                          children: [
                            Icon(Icons.storage_rounded,
                                size: 15, color: GrindColors.blue),
                            SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                'SQLite Offline DB • Cloud Database • Cloudinary • Cross-device',
                                style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 11, vertical: 6),
                              decoration: BoxDecoration(
                                color: (isOnline
                                        ? GrindColors.emerald
                                        : GrindColors.amber)
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: (isOnline
                                          ? GrindColors.emerald
                                          : GrindColors.amber)
                                      .withValues(alpha: 0.45),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isOnline
                                        ? Icons.local_fire_department_rounded
                                        : Icons.wifi_off_rounded,
                                    size: 14,
                                    color: isOnline
                                        ? GrindColors.emerald
                                        : GrindColors.amber,
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      isOnline ? 'LIVE SYNC' : 'OFFLINE MODE',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w900,
                                        color: isOnline
                                            ? GrindColors.emerald
                                            : GrindColors.amber,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Last sync: $syncLabel',
                              textAlign: TextAlign.right,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.5, color: muted),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _refreshing
                                  ? null
                                  : () => _refreshProfile(state),
                              style: FilledButton.styleFrom(
                                backgroundColor: GrindColors.redDark,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              icon: _refreshing
                                  ? const SizedBox(
                                      width: 15,
                                      height: 15,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.refresh_rounded, size: 17),
                              label: const Text('REFRESH',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12.5)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                await state.logout();
                                if (!context.mounted) return;
                                Navigator.of(context)
                                    .popUntil((route) => route.isFirst);
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: GrindColors.red,
                                side: BorderSide(
                                    color:
                                        GrindColors.red.withValues(alpha: 0.5)),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              icon: const Icon(Icons.logout_rounded, size: 17),
                              label: const Text('LOGOUT',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12.5)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const PrivacyLegalScreen(),
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: GrindColors.blue,
                                side: BorderSide(
                                  color:
                                      GrindColors.blue.withValues(alpha: 0.45),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              icon: const Icon(Icons.privacy_tip_outlined,
                                  size: 16),
                              label: const Text(
                                'PRIVACY & LEGAL',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final deleted = await showDeleteAccountDialog(
                                    context, state);
                                if (deleted && context.mounted) {
                                  Navigator.of(context)
                                      .popUntil((route) => route.isFirst);
                                }
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: GrindColors.red,
                                side: BorderSide(
                                  color:
                                      GrindColors.red.withValues(alpha: 0.55),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              icon: const Icon(
                                Icons.delete_forever_rounded,
                                size: 16,
                              ),
                              label: const Text(
                                'DELETE ACCOUNT',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // BODY METRICS CARD (matching Profile.jsx bottom card)
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: GrindColors.red.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.scale_rounded,
                                color: GrindColors.red, size: 22),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Body metrics',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.0,
                                    color: muted,
                                  ),
                                ),
                                Text(
                                  latestMetric != null
                                      ? '${_fmtNum(latestMetric.weight)} kg'
                                      : "Log today's weight",
                                  style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w900),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  [
                                    latestMetric != null
                                        ? '${latestMetric.date.day}/${latestMetric.date.month}/${latestMetric.date.year}'
                                        : 'No entries yet',
                                    if (bmiVal != null)
                                      'BMI ${bmiVal.toStringAsFixed(1)}',
                                  ].join(' • '),
                                  style: TextStyle(fontSize: 12, color: muted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () => _openLogBodyMetricsSheet(state),
                        style: FilledButton.styleFrom(
                          backgroundColor: GrindColors.red,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Text(
                          latestMetric != null ? 'Add entry' : 'Log weight',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // QUICK SHORTCUTS: 8-Step Setup, Achievements, History, Settings
              Card(
                margin: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.auto_awesome_rounded,
                          color: GrindColors.red),
                      title: const Text('Fitness Profile & 8-Step Setup',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(
                        user?.onboardingCompleted == true
                            ? '${user?.goal.toUpperCase()} • ${user?.trainingFrequency}d/wk split'
                            : 'Complete your 8-step personalized fitness blueprint',
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded, color: muted),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => const OnboardingScreen()),
                      ),
                    ),
                    Divider(height: 1, color: border),
                    ListTile(
                      leading: const Icon(Icons.military_tech_rounded,
                          color: GrindColors.amber),
                      title: const Text('Achievements & Trophies',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(
                        '$unlockedCount / ${state.achievements.length} badges unlocked',
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded, color: muted),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => const AchievementsScreen()),
                      ),
                    ),
                    Divider(height: 1, color: border),
                    ListTile(
                      leading: const Icon(Icons.history_rounded,
                          color: GrindColors.blue),
                      title: const Text('Workout History & Activity',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(
                        '${state.workouts.length} workouts • ${state.meals.length} meals logged',
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded, color: muted),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => const WorkoutsHistoryScreen()),
                      ),
                    ),
                    Divider(height: 1, color: border),
                    ListTile(
                      leading: const Icon(Icons.settings_rounded,
                          color: GrindColors.emerald),
                      title: const Text('App Settings & Notifications',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(
                        'Theme, units, rest timer, cloud sync & backup',
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded, color: muted),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => AppSettingsScreen(
                            onOpenOnboarding: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                  builder: (_) => const OnboardingScreen()),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
          SnackBar(content: Text(msg), duration: const Duration(seconds: 2)));
  }

  Color _muted(BuildContext ctx) => Theme.of(ctx).brightness == Brightness.dark
      ? GrindColors.darkMuted
      : GrindColors.lightMuted;

  Color _border(BuildContext ctx) => Theme.of(ctx).brightness == Brightness.dark
      ? GrindColors.darkBorder
      : GrindColors.lightBorder;
}

class _ProfileInfoField extends StatelessWidget {
  final String label;
  final String value;
  final Color muted;

  const _ProfileInfoField({
    required this.label,
    required this.value,
    required this.muted,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
                fontSize: 11.5, fontWeight: FontWeight.w700, color: muted),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _FullScreenProfilePhotoPage extends StatelessWidget {
  final UserProfile user;
  final VoidCallback onChangePhoto;

  const _FullScreenProfilePhotoPage({
    required this.user,
    required this.onChangePhoto,
  });

  @override
  Widget build(BuildContext context) {
    final memBytes = GrindUserAvatar.tryDecodeDataUri(user.profileImage);
    final url = user.profileImage ?? '';

    Widget imgWidget;
    if (memBytes != null) {
      imgWidget = Image.memory(memBytes, fit: BoxFit.contain);
    } else if (url.startsWith('http')) {
      imgWidget = Image.network(url, fit: BoxFit.contain);
    } else {
      imgWidget = GrindUserAvatar(user: user, radius: 120);
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(user.name,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w800)),
        actions: [
          TextButton.icon(
            onPressed: onChangePhoto,
            icon: const Icon(Icons.edit_rounded, color: Colors.white, size: 18),
            label: const Text('Change Photo',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.8,
          maxScale: 4.0,
          child: imgWidget,
        ),
      ),
    );
  }
}

/// Pure-Flutter WhatsApp-style interactive circular profile photo cropper:
/// Supports pinch-to-zoom, 1-finger drag pan, zoom slider (100% - 400%),
/// 90-degree rotation, reset, circular mask cutout + 3x3 alignment grid,
/// and crisp 512x512 high-quality image export with zero native UCrop issues.
class ProfilePhotoCropperScreen extends StatefulWidget {
  final Uint8List imageBytes;

  const ProfilePhotoCropperScreen({super.key, required this.imageBytes});

  @override
  State<ProfilePhotoCropperScreen> createState() =>
      _ProfilePhotoCropperScreenState();
}

class _ProfilePhotoCropperScreenState extends State<ProfilePhotoCropperScreen> {
  ui.Image? _workingImage;
  bool _exporting = false;
  double _zoom = 1.0;
  double _gestureStartZoom = 1.0;
  Offset _offset = Offset.zero;
  double _viewportSize = 320;

  @override
  void initState() {
    super.initState();
    unawaited(_decodeInitial());
  }

  @override
  void dispose() {
    _workingImage?.dispose();
    super.dispose();
  }

  Future<void> _decodeInitial() async {
    final codec = await ui.instantiateImageCodec(widget.imageBytes);
    final frame = await codec.getNextFrame();
    codec.dispose();
    if (!mounted) {
      frame.image.dispose();
      return;
    }
    setState(() => _workingImage = frame.image);
  }

  Future<void> _rotate90() async {
    final src = _workingImage;
    if (src == null) return;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final newW = src.height.toDouble();
    final newH = src.width.toDouble();
    canvas.translate(newW / 2, newH / 2);
    canvas.rotate(math.pi / 2);
    canvas.drawImage(src, Offset(-src.width / 2, -src.height / 2),
        Paint()..filterQuality = FilterQuality.high);
    final picture = recorder.endRecording();
    final rotated = await picture.toImage(src.height, src.width);
    picture.dispose();
    if (!mounted) {
      rotated.dispose();
      return;
    }
    src.dispose();
    setState(() {
      _workingImage = rotated;
      _offset = Offset.zero;
      _zoom = 1.0;
    });
  }

  void _resetTransform() {
    setState(() {
      _zoom = 1.0;
      _offset = Offset.zero;
    });
  }

  Offset _clampOffset(Offset rawOffset, double zoom, double d, ui.Image img) {
    final w = img.width.toDouble();
    final h = img.height.toDouble();
    final baseScale = math.max(d / w, d / h);
    final totalScale = baseScale * zoom;
    final dispW = w * totalScale;
    final dispH = h * totalScale;
    final maxDx = math.max(0.0, (dispW - d) / 2);
    final maxDy = math.max(0.0, (dispH - d) / 2);
    return Offset(
      rawOffset.dx.clamp(-maxDx, maxDx),
      rawOffset.dy.clamp(-maxDy, maxDy),
    );
  }

  Future<void> _confirmCrop() async {
    final img = _workingImage;
    if (img == null || _exporting) return;
    setState(() => _exporting = true);
    try {
      final w = img.width.toDouble();
      final h = img.height.toDouble();
      final d = _viewportSize;
      final baseScale = math.max(d / w, d / h);
      final totalScale = baseScale * _zoom;
      final dispW = w * totalScale;
      final dispH = h * totalScale;
      final clamped = _clampOffset(_offset, _zoom, d, img);

      final imgLeft = (d - dispW) / 2 + clamped.dx;
      final imgTop = (d - dispH) / 2 + clamped.dy;

      final srcLeft = ((0.0 - imgLeft) / totalScale).clamp(0.0, w - 1);
      final srcTop = ((0.0 - imgTop) / totalScale).clamp(0.0, h - 1);
      final srcW = (d / totalScale).clamp(1.0, w - srcLeft);
      final srcH = (d / totalScale).clamp(1.0, h - srcTop);

      const double outputSize = 512.0;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(srcLeft, srcTop, srcW, srcH),
        const Rect.fromLTWH(0, 0, outputSize, outputSize),
        Paint()..filterQuality = FilterQuality.high,
      );
      final picture = recorder.endRecording();
      final outImg = await picture.toImage(512, 512);
      picture.dispose();
      final byteData = await outImg.toByteData(format: ui.ImageByteFormat.png);
      outImg.dispose();
      if (byteData == null) {
        if (mounted) Navigator.of(context).pop(null);
        return;
      }
      final bytes = byteData.buffer.asUint8List();
      if (mounted) Navigator.of(context).pop(bytes);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context).size;
    _viewportSize =
        math.min(media.width - 32, media.height * 0.54).clamp(240.0, 380.0);
    final img = _workingImage;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text(
          'Move and Scale',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            onPressed: img == null ? null : _rotate90,
            tooltip: 'Rotate 90°',
            icon: const Icon(Icons.rotate_right_rounded, color: Colors.white),
          ),
          IconButton(
            onPressed: img == null ? null : _resetTransform,
            tooltip: 'Reset',
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
          ),
        ],
      ),
      body: img == null
          ? const Center(
              child: CircularProgressIndicator(color: GrindColors.red))
          : Column(
              children: [
                const SizedBox(height: 8),
                Text(
                  'Pinch or drag to fit inside the circle',
                  style:
                      TextStyle(color: GrindColors.darkMuted, fontSize: 12.5),
                ),
                Expanded(
                  child: Center(
                    child: SizedBox(
                      width: _viewportSize,
                      height: _viewportSize,
                      child: GestureDetector(
                        onScaleStart: (details) {
                          _gestureStartZoom = _zoom;
                        },
                        onScaleUpdate: (details) {
                          final nextZoom = (_gestureStartZoom * details.scale)
                              .clamp(1.0, 4.0);
                          final nextOffset = _clampOffset(
                            _offset + details.focalPointDelta,
                            nextZoom,
                            _viewportSize,
                            img,
                          );
                          setState(() {
                            _zoom = nextZoom;
                            _offset = nextOffset;
                          });
                        },
                        child: ClipRect(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Container(color: GrindColors.darkSurfaceDeep),
                              Builder(
                                builder: (_) {
                                  final w = img.width.toDouble();
                                  final h = img.height.toDouble();
                                  final baseScale = math.max(
                                      _viewportSize / w, _viewportSize / h);
                                  final totalScale = baseScale * _zoom;
                                  final dispW = w * totalScale;
                                  final dispH = h * totalScale;
                                  final clamped = _clampOffset(
                                      _offset, _zoom, _viewportSize, img);
                                  final left =
                                      (_viewportSize - dispW) / 2 + clamped.dx;
                                  final top =
                                      (_viewportSize - dispH) / 2 + clamped.dy;
                                  return Stack(
                                    children: [
                                      Positioned(
                                        left: left,
                                        top: top,
                                        width: dispW,
                                        height: dispH,
                                        child: RawImage(
                                            image: img, fit: BoxFit.fill),
                                      ),
                                    ],
                                  );
                                },
                              ),
                              IgnorePointer(
                                child: CustomPaint(
                                  painter: _CircularCropOverlayPainter(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    children: [
                      const Icon(Icons.zoom_out_rounded,
                          color: Colors.white70, size: 19),
                      Expanded(
                        child: Slider(
                          value: _zoom,
                          min: 1.0,
                          max: 4.0,
                          activeColor: GrindColors.red,
                          inactiveColor: Colors.white24,
                          onChanged: (v) {
                            setState(() {
                              _zoom = v;
                              _offset =
                                  _clampOffset(_offset, v, _viewportSize, img);
                            });
                          },
                        ),
                      ),
                      const Icon(Icons.zoom_in_rounded,
                          color: Colors.white70, size: 19),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 44,
                        child: Text(
                          '${(_zoom * 100).round()}%',
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _exporting
                                ? null
                                : () => Navigator.of(context).pop(null),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white24),
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                            ),
                            child: const Text('Cancel',
                                style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _exporting ? null : _confirmCrop,
                            style: FilledButton.styleFrom(
                              backgroundColor: GrindColors.emerald,
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                            ),
                            icon: _exporting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: Colors.white),
                                  )
                                : const Icon(Icons.check_rounded, size: 20),
                            label: Text(
                              _exporting ? 'Cropping...' : 'Done',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w900),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _CircularCropOverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final fullRect = Offset.zero & size;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;

    // Darken area outside the circular WhatsApp crop zone
    final overlayPath = Path()
      ..addRect(fullRect)
      ..addOval(Rect.fromCircle(center: center, radius: radius))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(
      overlayPath,
      Paint()..color = Colors.black.withValues(alpha: 0.62),
    );

    // Subtle 3x3 alignment grid inside circle
    canvas.save();
    canvas.clipPath(
        Path()..addOval(Rect.fromCircle(center: center, radius: radius)));
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(size.width / 3, 0),
        Offset(size.width / 3, size.height), gridPaint);
    canvas.drawLine(Offset(2 * size.width / 3, 0),
        Offset(2 * size.width / 3, size.height), gridPaint);
    canvas.drawLine(Offset(0, size.height / 3),
        Offset(size.width, size.height / 3), gridPaint);
    canvas.drawLine(Offset(0, 2 * size.height / 3),
        Offset(size.width, 2 * size.height / 3), gridPaint);
    canvas.restore();

    // Crisp white circle outline
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

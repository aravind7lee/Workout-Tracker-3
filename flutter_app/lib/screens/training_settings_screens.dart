import 'dart:async';

import '../services/grind_haptics.dart';
import '../widgets/glass.dart';
import '../widgets/reduce_motion_setting.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../models/workout_tip.dart';
import '../services/fcm_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';

class TrainingPreferencesScreen extends StatelessWidget {
  const TrainingPreferencesScreen({super.key});

  @override
  Widget build(BuildContext context) => const _SettingsForm(
        title: 'Preferences',
        notifications: false,
      );
}

class TrainingNotificationsScreen extends StatefulWidget {
  const TrainingNotificationsScreen({super.key});

  @override
  State<TrainingNotificationsScreen> createState() =>
      _TrainingNotificationsScreenState();
}

class _TrainingNotificationsScreenState
    extends State<TrainingNotificationsScreen> {
  late Future<List<TrainingNotificationRecord>> _inbox =
      context.read<AppState>().loadTrainingNotifications();

  void _refresh() => setState(
      () => _inbox = context.read<AppState>().loadTrainingNotifications());

  @override
  Widget build(BuildContext context) {
    final l10n = MaterialLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications'), actions: [
        IconButton(
            tooltip: 'Refresh notifications',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded)),
        IconButton(
          tooltip: 'Notification preferences',
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const _SettingsForm(
                title: 'Notification preferences', notifications: true),
          )),
          icon: const Icon(Icons.tune_rounded),
        ),
      ]),
      body: GrindPageContainer(
        child: FutureBuilder<List<TrainingNotificationRecord>>(
          future: _inbox,
          builder: (context, snapshot) {
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const GrindDataNotice(),
                if (snapshot.connectionState != ConnectionState.done)
                  const GrindSkeletonState(
                      label: 'Loading notifications',
                      layout: GrindSkeletonLayout.notifications)
                else if (snapshot.hasError)
                  GrindErrorState(
                      message: 'Could not load notifications.',
                      onRetry: _refresh)
                else if (snapshot.data?.isEmpty ?? true)
                  GrindEmptyState(
                    icon: Icons.notifications_none_rounded,
                    title: 'You’re all caught up',
                    subtitle:
                        'Alerts received in the app or opened from your device appear here.',
                    actionLabel: 'Done',
                    onAction: () => Navigator.of(context).maybePop(),
                  )
                else
                  for (final alert in snapshot.data!)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: GrindSurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                                l10n.formatShortDate(
                                    alert.receivedAt.toLocal()),
                                style: GrindText.mono(context)),
                            const SizedBox(height: 6),
                            Text(alert.title, style: GrindText.body(context)),
                            if (alert.body.isNotEmpty)
                              Text(alert.body,
                                  style: GrindText.caption(context)),
                          ],
                        ),
                      ),
                    ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SettingsForm extends StatefulWidget {
  const _SettingsForm({required this.title, required this.notifications});

  final String title;
  final bool notifications;

  @override
  State<_SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends State<_SettingsForm> {
  late UserSettingsRecord _draft = context.read<AppState>().settings;
  bool _busy = false;

  Future<void> _save() async {
    setState(() => _busy = true);
    var status = 'Preferences saved.';
    try {
      await context.read<AppState>().updateUserSettings(_draft);
      unawaited(GrindHaptics.light());
    } catch (_) {
      status = 'Could not save preferences. Try again.';
    }
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(GrindMessage(content: Text(status)));
  }

  Widget _choice<T>(String title, T current, Map<T, String> values,
          ValueChanged<T> update) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: GrindText.body(context)),
            Wrap(
              spacing: 8,
              runSpacing: 2,
              children: [
                for (final option in values.entries)
                  ChoiceChip(
                    label: Text(option.value),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    selected: current == option.key,
                    onSelected: _busy
                        ? null
                        : (selected) {
                            if (!selected || current == option.key) return;
                            unawaited(GrindHaptics.selection());
                            setState(() => update(option.key));
                          },
                  ),
              ],
            ),
          ],
        ),
      );

  Widget _switch(String title, bool value, ValueChanged<bool> update) =>
      SwitchListTile(
        title: Text(title),
        value: value,
        onChanged: _busy
            ? null
            : (next) {
                unawaited(GrindHaptics.selection());
                setState(() => update(next));
              },
      );

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton(
          onPressed: _busy ? null : _save,
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 48),
            shape: const StadiumBorder(),
          ),
          child: Text(_busy ? 'Saving…' : 'Save preferences'),
        ),
      ),
      body: GrindPageContainer(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const GrindDataNotice(),
            GrindSurfaceCard(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.notifications) ...[
                    _switch(
                        'Push notifications',
                        _draft.pushNotifications,
                        (on) =>
                            _draft = _draft.copyWith(pushNotifications: on)),
                    _switch(
                        'Email notifications',
                        _draft.emailNotifications,
                        (on) =>
                            _draft = _draft.copyWith(emailNotifications: on)),
                    _switch(
                        'Achievement alerts',
                        _draft.achievementAlerts,
                        (on) =>
                            _draft = _draft.copyWith(achievementAlerts: on)),
                    TextButton.icon(
                      onPressed: state.openAppNotificationSettings,
                      icon: const Icon(Icons.settings_outlined),
                      label: const Text('Device notification settings'),
                    ),
                  ] else ...[
                    SwitchListTile(
                        title: const Text('Dark mode'),
                        value: state.isDark,
                        onChanged: _busy
                            ? null
                            : (_) {
                                unawaited(GrindHaptics.selection());
                                state.toggleTheme();
                              }),
                    SwitchListTile(
                      title: const Text('Reduce transparency'),
                      subtitle: const Text(
                          'Use solid navigation, controls and surfaces'),
                      value: state.reduceTransparency,
                      onChanged: (value) {
                        unawaited(GrindHaptics.selection());
                        state.setReduceTransparency(value);
                      },
                    ),
                    const ReduceMotionSetting(
                        padding: EdgeInsets.symmetric(horizontal: 16)),
                    _choice(
                        'Weight units',
                        _draft.units,
                        const {'metric': 'kg', 'imperial': 'lb'},
                        (value) => _draft = _draft.copyWith(units: value)),
                    _choice(
                        'Time format',
                        _draft.timeFormat,
                        const {'12h': '12 hours', '24h': '24 hours'},
                        (value) => _draft = _draft.copyWith(timeFormat: value)),
                    _choice(
                        'Default rest timer',
                        _draft.defaultRestSeconds,
                        const {
                          30: '30 s',
                          60: '60 s',
                          90: '90 s',
                          120: '120 s',
                          180: '180 s'
                        },
                        (value) => _draft =
                            _draft.copyWith(defaultRestSeconds: value)),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Rest cue'),
                      subtitle:
                          const Text('Voice announces the final ten seconds'),
                      trailing: DropdownButton<RestCue>(
                        value: context.watch<AppState>().restCue,
                        onChanged: (cue) {
                          if (cue != null) {
                            context.read<AppState>().setRestCue(cue);
                          }
                        },
                        items: [
                          for (final cue in RestCue.values)
                            DropdownMenuItem(
                              value: cue,
                              child: Text(switch (cue) {
                                RestCue.voice => 'Voice',
                                RestCue.tone => 'Tone',
                                RestCue.off => 'Off',
                              }),
                            ),
                        ],
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Ghost Lifter'),
                      subtitle: const Text(
                          'Compare working sets with your last session'),
                      value: context.watch<AppState>().ghostLifter,
                      onChanged: (value) {
                        unawaited(GrindHaptics.selection());
                        context.read<AppState>().setGhostLifter(value);
                      },
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Replay workout tips'),
                      trailing: const Icon(Icons.replay_rounded),
                      onTap: () async {
                        await state.replayWorkoutTips();
                        if (!context.mounted) return;
                        await showGlassSheet<void>(
                          context: context,
                          showDragHandle: true,
                          builder: (_) => SafeArea(
                            child: ListView(
                              shrinkWrap: true,
                              padding: const EdgeInsets.all(16),
                              children: [
                                Text('Workout tips',
                                    style: GrindText.sectionTitle(context)),
                                for (final tip in WorkoutTip.values)
                                  ListTile(
                                      title: Text(tip.title),
                                      subtitle: Text(tip.body)),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    _switch('Automatic backup', _draft.autoSync,
                        (on) => _draft = _draft.copyWith(autoSync: on)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

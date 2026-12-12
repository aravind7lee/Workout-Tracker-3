import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/workout_reminders.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';

class WorkoutRemindersScreen extends StatefulWidget {
  const WorkoutRemindersScreen({super.key, this.fromOnboarding = false});

  final bool fromOnboarding;

  @override
  State<WorkoutRemindersScreen> createState() => _WorkoutRemindersScreenState();
}

class _WorkoutRemindersScreenState extends State<WorkoutRemindersScreen> {
  WorkoutReminderSchedule? _saved;
  bool _enabled = false;
  Set<int> _days = {};
  TimeOfDay _time = const TimeOfDay(hour: 18, minute: 0);
  bool _saving = false;
  bool _loading = true;
  bool _permissionDenied = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final schedule =
          await context.read<AppState>().loadWorkoutReminderSchedule();
      if (!mounted) return;
      setState(() {
        _saved = schedule;
        _enabled = schedule.enabled || widget.fromOnboarding;
        _days = {...schedule.weekdays};
        _time = TimeOfDay(hour: schedule.hour, minute: schedule.minute);
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load reminders.';
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    if (_enabled && _days.isEmpty) return;
    setState(() {
      _saving = true;
      _error = null;
      _permissionDenied = false;
    });
    final next = WorkoutReminderSchedule(
      enabled: _enabled,
      weekdays: {..._days},
      hour: _time.hour,
      minute: _time.minute,
    );
    try {
      await context.read<AppState>().saveWorkoutReminderSchedule(next);
      if (!mounted) return;
      if (widget.fromOnboarding) {
        Navigator.of(context).pop(true);
        return;
      }
      _saved = next;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reminder schedule saved.')),
      );
    } on WorkoutReminderPermissionException {
      _permissionDenied = true;
      _error = 'Allow notifications in device settings to schedule reminders.';
    } on UnsupportedError {
      _error = 'Workout reminders are available on Android and iOS.';
    } catch (_) {
      _error = 'Could not save your reminder schedule. Try again.';
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final l10n = MaterialLocalizations.of(context);
    final dayLabels = l10n.narrowWeekdays;
    const firstMonday = 4;
    return Scaffold(
      appBar: AppBar(title: const Text('Reminders')),
      body: GrindPageContainer(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const GrindDataNotice(),
            if (_loading)
              const GrindSkeletonState(label: 'Loading reminders')
            else if (_saved == null)
              GrindErrorState(message: _error!, onRetry: _load)
            else ...[
              GrindSurfaceCard(
                padding: EdgeInsets.zero,
                child: SwitchListTile(
                  title: const Text('Workout reminders'),
                  subtitle:
                      const Text('Repeat on selected days on this device.'),
                  value: _enabled,
                  onChanged: _saving
                      ? null
                      : (enabled) => setState(() => _enabled = enabled),
                ),
              ),
              if (_enabled) ...[
                const SizedBox(height: 16),
                Text('Training days', style: GrindText.sectionTitle(context)),
                const SizedBox(height: 4),
                Wrap(
                  runSpacing: 4,
                  children: [
                    for (var day = 1; day <= 7; day++)
                      Semantics(
                        label: l10n
                            .formatFullDate(
                                DateTime(2021, 1, firstMonday + day - 1))
                            .split(',')
                            .first,
                        selected: _days.contains(day),
                        child: SizedBox(
                          width: 48,
                          height: 52,
                          child: IconButton(
                            isSelected: _days.contains(day),
                            style: IconButton.styleFrom(
                              backgroundColor: _days.contains(day)
                                  ? GrindColors.red
                                  : GrindColors.cardOf(context),
                            ),
                            onPressed: _saving
                                ? null
                                : () => setState(() {
                                      if (!_days.remove(day)) _days.add(day);
                                    }),
                            icon: Text(dayLabels[day % 7]),
                          ),
                        ),
                      ),
                  ],
                ),
                if (_days.isEmpty)
                  Text('Select at least one day.',
                      style: GrindText.caption(context)),
                const SizedBox(height: 8),
                GrindSurfaceCard(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    title: const Text('Reminder time'),
                    subtitle: Text(l10n.formatTimeOfDay(_time,
                        alwaysUse24HourFormat:
                            state.settings.timeFormat == '24h')),
                    trailing: const Icon(Icons.schedule_outlined),
                    onTap: _saving
                        ? null
                        : () async {
                            final selected = await showTimePicker(
                                context: context, initialTime: _time);
                            if (mounted && selected != null) {
                              setState(() => _time = selected);
                            }
                          },
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                GrindErrorState(message: _error!),
              ],
              if (_permissionDenied)
                TextButton(
                  onPressed: state.openAppNotificationSettings,
                  child: const Text('Open device settings'),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed:
                    _saving || (_enabled && _days.isEmpty) ? null : _save,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  shape: const StadiumBorder(),
                ),
                child: Text(_saving ? 'Saving…' : 'Save reminder schedule'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

import '../services/grind_haptics.dart';
import '../widgets/glass.dart';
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
  List<ReminderSlot> _slots = [const ReminderSlot()];
  bool _saving = false;
  bool _loading = true;
  bool _permissionDenied = false;
  String? _error;

  bool get _valid => _slots.every((slot) => slot.weekdays.isNotEmpty);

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
        _slots = [
          for (final slot in schedule.slots)
            slot.copyWith(weekdays: {...slot.weekdays})
        ];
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

  void _addSlot() {
    if (_slots.length >= WorkoutReminderSchedule.maxSlots) return;
    final last = _slots.last;
    setState(() => _slots = [
          ..._slots,
          ReminderSlot(
            weekdays: {...last.weekdays},
            hour: (last.hour + 2) % 24,
            minute: last.minute,
          ),
        ]);
  }

  Future<void> _pickTime(int index) async {
    final slot = _slots[index];
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: slot.hour, minute: slot.minute),
    );
    if (!mounted || selected == null) return;
    setState(() => _slots[index] =
        slot.copyWith(hour: selected.hour, minute: selected.minute));
  }

  Future<void> _save() async {
    if (_enabled && !_valid) return;
    setState(() {
      _saving = true;
      _error = null;
      _permissionDenied = false;
    });
    final next = WorkoutReminderSchedule(
      enabled: _enabled,
      weekdays: _slots.first.weekdays,
      hour: _slots.first.hour,
      minute: _slots.first.minute,
      slots: [..._slots],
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
        GrindMessage(
          content: Text(_enabled
              ? '${_slots.length} reminder${_slots.length == 1 ? '' : 's'} saved.'
              : 'Reminders turned off.'),
        ),
      );
      Navigator.of(context).maybePop();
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
    final use24h = state.settings.timeFormat == '24h';
    return Scaffold(
      appBar: AppBar(title: const Text('Reminders')),
      body: GrindPageContainer(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
              16, 16, 16, 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            const GrindDataNotice(),
            if (_loading)
              const GrindSkeletonState(
                  label: 'Loading reminders',
                  layout: GrindSkeletonLayout.reminders)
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
                  onChanged: GrindHaptics.control(_saving
                      ? null
                      : (enabled) => setState(() => _enabled = enabled)),
                ),
              ),
              if (_enabled) ...[
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text('Schedules',
                          style: GrindText.sectionTitle(context)),
                    ),
                    Text(
                      '${_slots.length} of ${WorkoutReminderSchedule.maxSlots}',
                      style: GrindText.caption(context),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                for (var index = 0; index < _slots.length; index++)
                  _ReminderSlotCard(
                    key: ObjectKey(_slots[index]),
                    index: index,
                    slot: _slots[index],
                    use24h: use24h,
                    enabled: !_saving,
                    onDayToggled: (day) {
                      GrindHaptics.selection();
                      setState(() {
                        final days = {..._slots[index].weekdays};
                        if (!days.remove(day)) days.add(day);
                        _slots[index] = _slots[index].copyWith(weekdays: days);
                      });
                    },
                    onPickTime: () => _pickTime(index),
                    onRemove: _slots.length == 1
                        ? null
                        : () => setState(
                            () => _slots = [..._slots]..removeAt(index)),
                  ),
                if (_slots.length < WorkoutReminderSchedule.maxSlots)
                  OutlinedButton.icon(
                    onPressed: _saving ? null : _addSlot,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      shape: const StadiumBorder(),
                      side: BorderSide(color: GrindColors.borderOf(context)),
                      foregroundColor: GrindColors.textOf(context),
                    ),
                    icon: const Icon(Icons.add_alarm_rounded, size: 20),
                    label: const Text('Add reminder'),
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
                onPressed: _saving || (_enabled && !_valid) ? null : _save,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 52),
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

class _ReminderSlotCard extends StatelessWidget {
  const _ReminderSlotCard({
    super.key,
    required this.index,
    required this.slot,
    required this.use24h,
    required this.enabled,
    required this.onDayToggled,
    required this.onPickTime,
    required this.onRemove,
  });

  final int index;
  final ReminderSlot slot;
  final bool use24h;
  final bool enabled;
  final ValueChanged<int> onDayToggled;
  final VoidCallback onPickTime;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = MaterialLocalizations.of(context);
    final dayLabels = l10n.narrowWeekdays;
    const firstMonday = 4;
    final time = l10n.formatTimeOfDay(
        TimeOfDay(hour: slot.hour, minute: slot.minute),
        alwaysUse24HourFormat: use24h);
    return GrindSurfaceCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(GrindRadii.md),
                  onTap: enabled ? onPickTime : null,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: GrindColors.red.withValues(alpha: .12),
                            borderRadius: BorderRadius.circular(GrindRadii.md),
                          ),
                          child: const Icon(Icons.alarm_rounded,
                              color: GrindColors.red, size: 21),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('REMINDER ${index + 1}',
                                  style: GrindText.eyebrow(
                                      GrindColors.mutedOf(context))),
                              Text(
                                time,
                                style: GrindText.metric(context, size: 24),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(Icons.edit_outlined,
                            size: 16, color: GrindColors.mutedOf(context)),
                      ],
                    ),
                  ),
                ),
              ),
              if (onRemove != null)
                IconButton(
                  tooltip: 'Remove reminder ${index + 1}',
                  onPressed: enabled ? onRemove : null,
                  icon: Icon(Icons.delete_outline_rounded,
                      color: GrindColors.mutedOf(context)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: [
                for (var day = 1; day <= 7; day++) ...[
                  if (day > 1) const SizedBox(width: 6),
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: slot.weekdays.contains(day),
                      label: l10n
                          .formatFullDate(
                              DateTime(2021, 1, firstMonday + day - 1))
                          .split(',')
                          .first,
                      child: ExcludeSemantics(
                        child: _DayChip(
                          label: dayLabels[day % 7],
                          selected: slot.weekdays.contains(day),
                          onTap: enabled ? () => onDayToggled(day) : null,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (slot.weekdays.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Select at least one day.',
                  style: GrindText.caption(context,
                      color: GrindColors.redTextOf(context))),
            ),
        ],
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({required this.label, required this.selected, this.onTap});

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: Material(
        color: selected ? GrindColors.red : GrindColors.cardElevatedOf(context),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : GrindColors.textOf(context),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

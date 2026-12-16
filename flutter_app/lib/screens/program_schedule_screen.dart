import 'workout_session_screen.dart';
import 'package:flutter/material.dart';

import '../services/grind_haptics.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import 'activity_history_screen.dart';

typedef ScheduledTraining = ({
  int weekday,
  String name,
  String detail,
  List<String> exercises,
  VoidCallback? onOpen,
  String actionLabel,
});

class ProgramScheduleScreen extends StatefulWidget {
  const ProgramScheduleScreen({
    super.key,
    required this.title,
    required this.sessions,
    this.program = false,
    this.onEditDay,
  });

  final String title;
  final List<ScheduledTraining> sessions;
  final bool program;
  final ValueChanged<int>? onEditDay;

  @override
  State<ProgramScheduleScreen> createState() => _ProgramScheduleScreenState();
}

class _ProgramScheduleScreenState extends State<ProgramScheduleScreen> {
  static const _programWeeks = 12;
  int _week = 0;
  int _day = DateTime.now().weekday;

  @override
  Widget build(BuildContext context) {
    final l10n = MaterialLocalizations.of(context);
    final now = DateTime.now();
    final monday =
        DateTime(now.year, now.month, now.day - now.weekday + 1 + _week * 7);
    DateTime date(int index) =>
        DateTime(monday.year, monday.month, monday.day + index - 1);
    final days = widget.sessions.where((session) => session.weekday == _day);
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.program ? 'Program weeks' : 'Week calendar'),
          actions: const [HistoryCalendarButton(area: HistoryArea.workout)]),
      body: GrindPageContainer(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            const GrindDataNotice(),
            Text(widget.title, style: GrindText.pageTitle(context)),
            const SizedBox(height: 8),
            if (widget.program)
              Text('The training schedule repeats each week.',
                  style: GrindText.caption(context)),
            const SizedBox(height: 8),
            GrindSurfaceCard(
              emberCorner: widget.program,
              padding: const EdgeInsets.all(8),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Previous week',
                        onPressed: widget.program && _week == 0
                            ? null
                            : () => GrindHaptics.select(_week, _week - 1,
                                (next) => setState(() => _week = next)),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Expanded(
                        child: Text(
                          widget.program
                              ? 'Week ${_week + 1}'
                              : l10n.formatShortDate(monday),
                          style: GrindText.mono(context),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next week',
                        onPressed: widget.program && _week == _programWeeks - 1
                            ? null
                            : () => GrindHaptics.select(_week, _week + 1,
                                (next) => setState(() => _week = next)),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                  if (widget.program)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (var week = 0; week < _programWeeks; week++)
                            SizedBox(
                              width: 48,
                              child: TextButton(
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  backgroundColor: _week == week
                                      ? GrindColors.accentTintOf(context)
                                      : null,
                                  foregroundColor: _week == week
                                      ? GrindColors.redTextOf(context)
                                      : GrindColors.mutedOf(context),
                                ),
                                onPressed: () => GrindHaptics.select(
                                    _week,
                                    week,
                                    (next) => setState(() => _week = next)),
                                child: Semantics(
                                  selected: _week == week,
                                  child: Text('${week + 1}',
                                      semanticsLabel: 'Week ${week + 1}',
                                      style: const TextStyle(
                                          fontFeatures: GrindText.tabular)),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      for (var day = 1; day <= 7; day++)
                        Semantics(
                          label: l10n.formatFullDate(date(day)),
                          selected: day == _day,
                          child: SizedBox(
                            width: 48,
                            height: 52,
                            child: IconButton(
                              tooltip: l10n.formatFullDate(date(day)),
                              isSelected: day == _day,
                              style: IconButton.styleFrom(
                                backgroundColor: day == _day
                                    ? GrindColors.red
                                    : GrindColors.cardElevatedOf(context),
                                foregroundColor:
                                    day == _day ? Colors.white : null,
                              ),
                              onPressed: () => GrindHaptics.select(_day, day,
                                  (next) => setState(() => _day = next)),
                              icon: Text('${date(day).day}'),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(l10n.formatFullDate(date(_day)),
                style: GrindText.body(context)),
            const SizedBox(height: 12),
            if (widget.onEditDay case final edit?)
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () => edit(_day),
                  style:
                      OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
                  icon: const Icon(Icons.edit_calendar_outlined),
                  label: const Text('Assign routines'),
                ),
              ),
            if (days.isEmpty)
              GrindEmptyState(
                icon: Icons.event_available_rounded,
                title: 'No workout scheduled',
                subtitle: 'Choose another day to see its training plan.',
                actionLabel: 'Start a workout',
                onAction: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const WorkoutSessionScreen())),
              ),
            for (final session in days)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: GrindSurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(session.name, style: GrindText.pageTitle(context)),
                      if (session.detail.isNotEmpty)
                        Text(session.detail, style: GrindText.caption(context)),
                      for (final exercise in session.exercises)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(exercise, style: GrindText.body(context)),
                        ),
                      if (session.onOpen != null) ...[
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: session.onOpen,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            shape: const StadiumBorder(),
                          ),
                          child: Text(session.actionLabel),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

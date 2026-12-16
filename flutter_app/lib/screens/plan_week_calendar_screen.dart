import '../services/grind_haptics.dart';
import '../widgets/glass.dart';
import 'plans_splits_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../state/app_state.dart';
import '../widgets/grindx_widgets.dart';
import 'program_schedule_screen.dart';
import 'workout_session_screen.dart';
import 'activity_history_screen.dart';

class PlanWeekCalendarScreen extends StatefulWidget {
  const PlanWeekCalendarScreen({super.key});

  @override
  State<PlanWeekCalendarScreen> createState() => _PlanWeekCalendarScreenState();
}

class _PlanWeekCalendarScreenState extends State<PlanWeekCalendarScreen> {
  late Future<Map<int, Set<String>>> _load =
      context.read<AppState>().loadPlanCalendar();
  Map<int, Set<String>>? _schedule;
  bool _editing = false;

  Future<void> _edit(int day, Map<int, Set<String>> schedule,
      List<WorkoutPlanRecord> routines) async {
    if (_editing) return;
    _editing = true;
    final state = context.read<AppState>();
    final selected = {...?schedule[day]};
    try {
      final accepted = await showGlassSheet<bool>(
        context: context,
        showDragHandle: true,
        useSafeArea: true,
        isScrollControlled: true,
        builder: (sheet) => StatefulBuilder(
          builder: (sheet, update) => SafeArea(
            top: false,
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                if (routines.isEmpty)
                  GrindEmptyState(
                    icon: Icons.event_note_outlined,
                    title: 'No routines to assign',
                    subtitle:
                        'Save a routine from Workouts to add it to your week.',
                    actionLabel: 'Create a routine',
                    onAction: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => const PlansSplitsScreen())),
                  )
                else ...[
                  for (final routine in routines)
                    CheckboxListTile(
                      title: Text(routine.name),
                      value: selected.contains(routine.localId),
                      onChanged: GrindHaptics.control((enabled) => update(() {
                            if (enabled == true) {
                              selected.add(routine.localId);
                            } else {
                              selected.remove(routine.localId);
                            }
                          })),
                    ),
                  FilledButton(
                    onPressed: () => Navigator.pop(sheet, true),
                    child: const Text('Save assignments'),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
      if (accepted != true || !mounted) return;
      final next = {...schedule, day: selected};
      await state.savePlanCalendar(next);
      if (mounted) setState(() => _schedule = next);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          GrindMessage(content: Text('Could not save assignments. Try again.')),
        );
      }
    } finally {
      _editing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final routines = context.watch<AppState>().plans;
    return FutureBuilder<Map<int, Set<String>>>(
      future: _load,
      builder: (context, snapshot) {
        final schedule = _schedule ?? snapshot.data;
        if (schedule == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Week calendar'), actions: const [
              HistoryCalendarButton(area: HistoryArea.workout)
            ]),
            body: GrindPageContainer(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (snapshot.hasError)
                    GrindErrorState(
                        message: 'Could not load your plan calendar.',
                        onRetry: () => setState(() => _load =
                            context.read<AppState>().loadPlanCalendar()))
                  else
                    const GrindSkeletonState(
                        label: 'Loading calendar',
                        layout: GrindSkeletonLayout.calendar),
                ],
              ),
            ),
          );
        }
        return ProgramScheduleScreen(
          title: 'Routine schedule',
          onEditDay: (day) => _edit(day, schedule, routines),
          sessions: [
            for (final entry in schedule.entries)
              for (final routine in routines)
                if (entry.value.contains(routine.localId))
                  (
                    weekday: entry.key,
                    name: routine.name,
                    detail: routine.description,
                    exercises: [
                      for (final item in routine.exercises) item.name
                    ],
                    onOpen: () =>
                        Navigator.of(context).push(MaterialPageRoute<bool>(
                          builder: (_) =>
                              WorkoutSessionScreen(initialPlan: routine),
                        )),
                    actionLabel: 'Open workout',
                  ),
          ],
        );
      },
    );
  }
}

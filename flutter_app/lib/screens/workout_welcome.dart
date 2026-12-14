import 'package:flutter/material.dart';

import '../state/workout_start.dart';
import '../theme/app_theme.dart';
import '../widgets/glass.dart';
import 'workout_session_screen.dart';

enum WorkoutWelcomeChoice { light, normal }

Future<WorkoutWelcomeChoice?> showWorkoutWelcome(
  BuildContext context, {
  required WorkoutStart start,
  WorkoutStart? light,
  bool comeback = false,
}) =>
    showGlassSheet<WorkoutWelcomeChoice>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(comeback ? 'Welcome back' : 'You’re at the gym',
                  style: GrindText.pageTitle(context)),
              const SizedBox(height: 8),
              Text(
                light != null
                    ? 'Ease back in with a lighter session, or pick up your usual training.'
                    : comeback
                        ? 'Start with a session at your own pace.'
                        : 'Your workout is ready when you are.',
              ),
              const SizedBox(height: 16),
              Text(start.title, style: GrindText.sectionTitle(context)),
              const SizedBox(height: 4),
              Text(start.detail, style: GrindText.caption(context)),
              const SizedBox(height: 16),
              if (light != null)
                FilledButton(
                  style:
                      FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: () =>
                      Navigator.pop(context, WorkoutWelcomeChoice.light),
                  child: const Text('Start light'),
                ),
              if (light != null)
                OutlinedButton(
                  style:
                      OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: () =>
                      Navigator.pop(context, WorkoutWelcomeChoice.normal),
                  child: const Text('Start normal'),
                )
              else
                FilledButton.icon(
                  style:
                      FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: () =>
                      Navigator.pop(context, WorkoutWelcomeChoice.normal),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(start.action),
                ),
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: () => Navigator.pop(context),
                child: const Text('Not now'),
              ),
            ],
          ),
        ),
      ),
    );

Future<void> openWorkoutSession(
  BuildContext context, {
  required WorkoutStart start,
  double dragDistance = 0,
}) {
  final reduce = MediaQuery.disableAnimationsOf(context);
  final height = MediaQuery.sizeOf(context).height;
  return Navigator.of(context).push<void>(PageRouteBuilder<void>(
    transitionDuration:
        reduce ? Duration.zero : const Duration(milliseconds: 280),
    reverseTransitionDuration:
        reduce ? Duration.zero : const Duration(milliseconds: 250),
    pageBuilder: (_, __, ___) => WorkoutSessionScreen(todayStart: start),
    transitionsBuilder: (_, animation, __, child) => SlideTransition(
      position: Tween(
        begin: Offset(0, (1 - dragDistance / height).clamp(0.0, 1.0)),
        end: Offset.zero,
      ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(animation),
      child: child,
    ),
  ));
}

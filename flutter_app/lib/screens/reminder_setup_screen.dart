import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import 'workout_reminders_screen.dart';

class ReminderSetupScreen extends StatelessWidget {
  const ReminderSetupScreen({super.key});

  Future<void> _chooseSchedule(BuildContext context) async {
    final navigator = Navigator.of(context);
    final saved = await navigator.push<bool>(MaterialPageRoute(
      builder: (_) => const WorkoutRemindersScreen(fromOnboarding: true),
    ));
    if (context.mounted && saved == true) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Workout reminders')),
      body: SafeArea(
        top: false,
        child: GrindPageContainer(
          maxWidth: 480,
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: GrindSurfaceCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.notifications_none_rounded,
                            size: 36, color: GrindColors.textOf(context)),
                        const SizedBox(height: 16),
                        Text('Make time to train',
                            style: GrindText.pageTitle(context)),
                        const SizedBox(height: 8),
                        Text(
                          'Pick your training days and times. Add several reminders a day if you like; GrindX notifies you on this device.',
                          style: GrindText.body(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FilledButton(
                        onPressed: () => _chooseSchedule(context),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          shape: const StadiumBorder(),
                        ),
                        child: const Text('Choose a schedule'),
                      ),
                      const SizedBox(height: 4),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          foregroundColor: GrindColors.textOf(context),
                        ),
                        child: const Text('Not now'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

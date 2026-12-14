import '../services/grind_haptics.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';

typedef WorkoutFeedback = ({int? rating, String notes});

class WorkoutFeedbackScreen extends StatefulWidget {
  const WorkoutFeedbackScreen(
      {super.key,
      required this.title,
      required this.summary,
      required this.initial});

  final String title;
  final String summary;
  final WorkoutFeedback initial;

  @override
  State<WorkoutFeedbackScreen> createState() => _WorkoutFeedbackScreenState();
}

class _WorkoutFeedbackScreenState extends State<WorkoutFeedbackScreen> {
  late int? _rating = widget.initial.rating;
  late final _notes = TextEditingController(text: widget.initial.notes);

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const ratings = ['Very hard', 'Hard', 'Okay', 'Good', 'Great'];
    return Scaffold(
      appBar: AppBar(title: const Text('Workout feedback')),
      body: GrindPageContainer(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            const GrindDataNotice(),
            Text('How was it?', style: GrindText.pageTitle(context)),
            const SizedBox(height: 8),
            GrindSurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(widget.title, style: GrindText.body(context)),
                  Text(widget.summary, style: GrindText.mono(context)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text('Session rating (optional)', style: GrindText.body(context)),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (var i = 0; i < ratings.length; i++)
                  ChoiceChip(
                    label: Text(ratings[i]),
                    selected: _rating == i + 1,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: GrindHaptics.control((selected) =>
                        setState(() => _rating = selected ? i + 1 : null)),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _notes,
              minLines: 3,
              maxLines: 6,
              maxLength: 1000,
              decoration: const InputDecoration(
                labelText: 'Workout notes (optional)',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(
                  context, (rating: _rating, notes: _notes.text.trim())),
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 48),
                shape: const StadiumBorder(),
              ),
              child: const Text('Save workout'),
            ),
          ],
        ),
      ),
    );
  }
}

class WorkoutPausedScreen extends StatelessWidget {
  const WorkoutPausedScreen(
      {super.key,
      required this.elapsed,
      required this.title,
      required this.completedSets});

  final String title;
  final String elapsed;
  final int completedSets;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Pause')),
        body: GrindPageContainer(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
            children: [
              const GrindDataNotice(),
              GrindSurfaceCard(
                child: Column(
                  children: [
                    Icon(Icons.pause_circle_outline_rounded,
                        size: 56, color: GrindColors.redTextOf(context)),
                    const SizedBox(height: 12),
                    Text('Session paused', style: GrindText.pageTitle(context)),
                    const SizedBox(height: 6),
                    Text(title,
                        textAlign: TextAlign.center,
                        style: GrindText.body(context)),
                    const SizedBox(height: 14),
                    Text('$elapsed / $completedSets sets completed',
                        textAlign: TextAlign.center,
                        style: GrindText.mono(context)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  shape: const StadiumBorder(),
                ),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Resume workout'),
              ),
            ],
          ),
        ),
      );
}

class WorkoutNotesSheet extends StatefulWidget {
  const WorkoutNotesSheet({super.key, required this.initial});

  final String initial;

  @override
  State<WorkoutNotesSheet> createState() => _WorkoutNotesSheetState();
}

class _WorkoutNotesSheetState extends State<WorkoutNotesSheet> {
  late final _notes = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
              16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
          child: GrindPageContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Workout notes', style: GrindText.pageTitle(context)),
                const SizedBox(height: 12),
                TextField(
                  controller: _notes,
                  minLines: 3,
                  maxLines: 6,
                  maxLength: 1000,
                  decoration: const InputDecoration(labelText: 'Notes'),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => Navigator.pop(context, _notes.text.trim()),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('Save notes'),
                ),
              ],
            ),
          ),
        ),
      );
}

typedef WorkoutRestSettings = ({int seconds, bool autoStart});

class WorkoutRestSettingsScreen extends StatefulWidget {
  const WorkoutRestSettingsScreen(
      {super.key, required this.initial, required this.presets});

  final WorkoutRestSettings initial;
  final List<int> presets;

  @override
  State<WorkoutRestSettingsScreen> createState() =>
      _WorkoutRestSettingsScreenState();
}

class _WorkoutRestSettingsScreenState extends State<WorkoutRestSettingsScreen> {
  late WorkoutRestSettings _settings = widget.initial;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Session settings')),
        body: GrindPageContainer(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const GrindDataNotice(),
              GrindSurfaceCard(
                padding: EdgeInsets.zero,
                child: SwitchListTile(
                  title: const Text('Start rest automatically'),
                  subtitle:
                      const Text('Start the timer when you complete a set.'),
                  value: _settings.autoStart,
                  onChanged: GrindHaptics.control((enabled) => setState(() =>
                      _settings =
                          (seconds: _settings.seconds, autoStart: enabled))),
                ),
              ),
              const SizedBox(height: 16),
              Text('Rest duration', style: GrindText.sectionTitle(context)),
              Wrap(
                spacing: 8,
                children: [
                  for (final seconds in widget.presets)
                    ChoiceChip(
                      label: Text('$seconds s'),
                      selected: _settings.seconds == seconds,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onSelected: GrindHaptics.choice(() => setState(() =>
                          _settings = (
                            seconds: seconds,
                            autoStart: _settings.autoStart
                          ))),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(context, _settings),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  shape: const StadiumBorder(),
                ),
                child: const Text('Apply to this session'),
              ),
            ],
          ),
        ),
      );
}

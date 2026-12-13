enum WorkoutTip {
  swipe('Swipe a set',
      'Swipe toward the start to delete or toward the end to duplicate. Long-press a set for the same options.'),
  plates('Load the bar',
      'Open the plate calculator to see which plates go on each side.'),
  rest('Manage rest',
      'Tap the rest timer to pause or resume. Open the timer for preset and auto-start controls.'),
  ghost('Chase your last set',
      'Ghost Lifter compares weight × reps against the matching working set from your last workout.');

  const WorkoutTip(this.title, this.body);

  final String title;
  final String body;
}

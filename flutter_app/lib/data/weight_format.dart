/// Formats a weight already converted to the user's display unit.
String formatWorkoutWeight(double value) {
  if (value.truncateToDouble() == value) return value.toInt().toString();
  return value.toStringAsFixed(1);
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Feedback for explicit user actions. Call from the action handler only.
abstract final class GrindHaptics {
  static const key = 'workoutHaptics';

  /// Off when the person turned vibration off in Settings.
  static bool enabled = true;
  static void select<T>(T current, T next, void Function(T) update) {
    if (current == next) return;
    unawaited(selection());
    update(next);
  }

  static void Function(T)? control<T>(void Function(T)? action) =>
      action == null
          ? null
          : (value) {
              unawaited(selection());
              action(value);
            };

  /// For exclusive chips, tapping the selected item proposes deselection.
  static void Function(bool)? choice(void Function()? action) => action == null
      ? null
      : (selected) {
          if (!selected) return;
          unawaited(selection());
          action();
        };

  /// These calendars pulse when browsing on Android. Use the quiet Material
  /// picker behavior so feedback can be reserved for a confirmed date change.
  static Widget confirmedDatePicker(BuildContext context, Widget? child) {
    final theme = Theme.of(context);
    return switch (theme.platform) {
      TargetPlatform.android || TargetPlatform.fuchsia => Theme(
          data: theme.copyWith(platform: TargetPlatform.iOS), child: child!),
      _ => child!,
    };
  }

  static Future<void> selection() =>
      enabled ? HapticFeedback.selectionClick() : Future.value();
  static Future<void> light() =>
      enabled ? HapticFeedback.lightImpact() : Future.value();
  static Future<void> medium() =>
      enabled ? HapticFeedback.mediumImpact() : Future.value();
  static Future<void> heavy() =>
      enabled ? HapticFeedback.heavyImpact() : Future.value();
}

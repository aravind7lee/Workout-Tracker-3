import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/grind_haptics.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'glass.dart';

/// Settings › Reduce motion: follow the phone, or always on or off.
class ReduceMotionSetting extends StatelessWidget {
  const ReduceMotionSetting({super.key, this.padding = EdgeInsets.zero});

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          Text('Reduce motion',
              style: GrindText.body(context, size: 15)
                  .copyWith(fontWeight: FontWeight.w700)),
          Text('Fewer animations, page slides and count-ups',
              style: GrindText.caption(context)),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'system', label: Text('System')),
                ButtonSegment(value: 'on', label: Text('On')),
                ButtonSegment(value: 'off', label: Text('Off')),
              ],
              selected: {state.motionMode},
              onSelectionChanged: (choice) async {
                unawaited(GrindHaptics.selection());
                try {
                  await state.updateFeatureData(
                      AppState.motionKey, (_) => choice.single);
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(GrindMessage(
                        content: const Text(
                            'Could not save Reduce motion. Try again.')));
                  }
                }
              },
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

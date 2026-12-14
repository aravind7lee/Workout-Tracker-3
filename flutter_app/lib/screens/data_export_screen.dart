import '../services/grind_haptics.dart';
import '../widgets/glass.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';

Future<Map<String, Object?>> localBackup(AppState state) async {
  final (cardio, features) = await (
    state.loadCardioBackup(),
    state.loadFeatureData(),
  ).wait;
  return {
    'exportedAt': DateTime.now().toIso8601String(),
    'app': 'GRIND-X',
    'localFeatures': features,
    'user': state.currentUser?.toJson(),
    'settings': state.settings.toJson(),
    'workouts': [
      for (final w in state.workouts)
        {
          'localId': w.localId,
          if (w.remoteId != null) 'remoteId': w.remoteId,
          'synced': w.synced,
          ...w.toApiPayload(),
          if (w.rating != null) 'rating': w.rating,
        },
    ],
    'plans': [
      for (final plan in state.plans)
        {
          'localId': plan.localId,
          if (plan.remoteId != null) 'remoteId': plan.remoteId,
          'updatedAt': plan.updatedAt.toIso8601String(),
          'synced': plan.synced,
          ...plan.toApiPayload(),
        },
    ],
    'customExercises':
        state.customExercises.map((item) => item.toJson()).toList(),
    'customSplits': state.customSplits.map((s) => s.toJson()).toList(),
    'meals': [
      for (final meal in state.meals)
        {
          'localId': meal.localId,
          if (meal.remoteId != null) 'remoteId': meal.remoteId,
          'synced': meal.synced,
          ...meal.toApiPayload(),
        },
    ],
    'bodyMetrics': [
      for (final metric in state.bodyMetrics)
        {
          'localId': metric.localId,
          if (metric.remoteId != null) 'remoteId': metric.remoteId,
          'synced': metric.synced,
          ...metric.toApiPayload(),
        },
    ],
    'nutritionTargets': state.nutritionTargets.toJson(),
    'dailyStepGoal': state.dailyStepGoal,
    'dailySteps': [
      for (final day in cardio.steps) {...day.toJson(), 'synced': day.synced},
    ],
    'cardioSessions': [
      for (final session in cardio.sessions)
        {...session.toJson(), 'synced': session.synced},
    ],
  };
}

String localBackupCsv(Map<String, Object?> backup) {
  String field(String value) => '"${value.replaceAll('"', '""')}"';
  return [
    'collection,index,json',
    for (final entry in backup.entries)
      if (entry.value case final List<Object?> rows)
        for (final (index, row) in rows.indexed)
          '${field(entry.key)},$index,${field(jsonEncode(row))}'
      else
        '${field(entry.key)},0,${field(jsonEncode(entry.value))}',
  ].join('\r\n');
}

enum _ExportFormat { json, csv }

class DataExportScreen extends StatefulWidget {
  const DataExportScreen({super.key});

  @override
  State<DataExportScreen> createState() => _DataExportScreenState();
}

class _DataExportScreenState extends State<DataExportScreen> {
  _ExportFormat _format = _ExportFormat.json;
  bool _copying = false;

  Future<void> _copy() async {
    setState(() => _copying = true);
    String message;
    try {
      final json = _format == _ExportFormat.json;
      final data = await localBackup(context.read<AppState>());
      if (!mounted) return;
      final text = json
          ? const JsonEncoder.withIndent('  ').convert(data)
          : localBackupCsv(data);
      await Clipboard.setData(ClipboardData(text: text));
      message = '${_format.name.toUpperCase()} copied to clipboard.';
    } catch (_) {
      message = 'Could not copy the backup. Try again.';
    }
    if (!mounted) return;
    setState(() => _copying = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(GrindMessage(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Export data')),
      body: GrindPageContainer(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const GrindDataNotice(),
            Text('Backup format', style: GrindText.pageTitle(context)),
            const SizedBox(height: 12),
            GrindSurfaceCard(
              padding: EdgeInsets.zero,
              child: RadioGroup<_ExportFormat>(
                groupValue: _format,
                onChanged: (format) {
                  if (format != null && !_copying) {
                    GrindHaptics.select(_format, format,
                        (next) => setState(() => _format = next));
                  }
                },
                child: const Column(
                  children: [
                    RadioListTile(
                        value: _ExportFormat.json,
                        title: Text('JSON'),
                        subtitle: Text('Structured backup')),
                    RadioListTile(
                        value: _ExportFormat.csv,
                        title: Text('CSV'),
                        subtitle: Text(
                            'One record per row, with JSON for nested fields')),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
                '${state.workouts.length} workouts / ${state.plans.length} routines / ${state.bodyMetrics.length} weigh-ins',
                style: GrindText.mono(context)),
            const SizedBox(height: 8),
            Text(
                'Your backup includes profile details, training notes, and recorded GPS routes.',
                style: GrindText.body(context)),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _copying ? null : _copy,
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 48),
                shape: const StadiumBorder(),
              ),
              icon: const Icon(Icons.content_copy_rounded),
              label: Text(
                  _copying ? 'Copying…' : 'Copy ${_format.name.toUpperCase()}'),
            ),
          ],
        ),
      ),
    );
  }
}

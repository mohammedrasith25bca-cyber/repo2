import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/exercise.dart';
import '../models/personal_record.dart';
import '../providers/pr_provider.dart';
import '../providers/settings_provider.dart';
import '../utils/calculators.dart';
import '../utils/formatters.dart';
import '../widgets/empty_state.dart';
import '../widgets/history_tile.dart';
import '../widgets/progress_chart.dart';
import '../widgets/unit_badge.dart';
import 'log_pr_screen.dart';

/// Displays progression chart, best stats, and all PR logs for one exercise.
class ExerciseDetailScreen extends StatelessWidget {
  const ExerciseDetailScreen({super.key, required this.exerciseId});

  final String exerciseId;

  Future<void> _confirmDeleteExercise(
    BuildContext context,
    Exercise exercise,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Exercise?'),
        content: Text(
          'Remove "${exercise.name}" and all of its logged records?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      final prProvider = context.read<PrProvider>();
      await prProvider.deleteExercise(exercise.id);
      if (!context.mounted) return;
      if (prProvider.hasError) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              prProvider.errorMessage ?? 'Could not delete exercise.',
            ),
          ),
        );
        return;
      }
      Navigator.of(context).pop();
    }
  }

  Future<void> _deleteWithUndo(
    BuildContext context,
    PersonalRecord record,
  ) async {
    final prProvider = context.read<PrProvider>();
    final removed = await prProvider.deleteRecord(record.id);
    if (!context.mounted) return;
    if (removed == null) {
      final error = prProvider.errorMessage;
      if (error != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error)));
      }
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Record deleted.'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => prProvider.restoreRecord(removed),
          ),
        ),
      );
  }

  Future<void> _confirmDeleteRecord(
    BuildContext context,
    PersonalRecord record,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Record?'),
        content: const Text(
          'Delete this personal record? You can undo this action afterward.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await _deleteWithUndo(context, record);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prProvider = context.watch<PrProvider>();
    final unit = context.watch<SettingsProvider>().preferredWeightUnit;
    final exercise = prProvider.exerciseById(exerciseId);

    if (exercise == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Exercise')),
        body: const EmptyState(
          icon: Icons.help_outline_rounded,
          title: 'Exercise not found',
          message: 'This exercise may have been deleted.',
        ),
      );
    }

    final records = prProvider.recordsForExercise(exercise.id);
    final chronological = prProvider.chronologicalRecordsForExercise(
      exercise.id,
    );
    final best = prProvider.bestRecordForExercise(
      exercise.id,
      preferredWeightUnit: unit,
    );

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    String? est1Rm;
    if (best != null &&
        exercise.metricType == MetricType.weight &&
        (best.reps ?? 1) > 1) {
      final converted = AppFormatters.convertWeight(
        best.value,
        best.unit,
        unit,
      );
      final est = AppCalculators.estimatedOneRepMax(converted, best.reps);
      est1Rm = '${AppFormatters.formatNumber(est)} $unit';
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          exercise.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (exercise.isCustom)
            IconButton(
              tooltip: 'Delete custom exercise',
              onPressed: () => _confirmDeleteExercise(context, exercise),
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => LogPrScreen(initialExerciseId: exercise.id),
            ),
          );
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('Log PR'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          // Best PR hero card
          Card(
            color: scheme.primaryContainer.withValues(alpha: 0.65),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      UnitBadge(
                        label: exercise.category.label,
                        icon: exercise.category.icon,
                        backgroundColor: scheme.surface.withValues(alpha: 0.7),
                        foregroundColor: scheme.onSurface,
                      ),
                      UnitBadge(
                        label: exercise.recordType.label,
                        backgroundColor: scheme.surface.withValues(alpha: 0.7),
                        foregroundColor: scheme.onSurface,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Current Personal Record',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onPrimaryContainer.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    best != null
                        ? AppFormatters.formatRecordValue(
                            best,
                            exercise.metricType,
                            preferredWeightUnit: unit,
                          )
                        : 'No records yet',
                    style: theme.textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: scheme.onPrimaryContainer,
                      letterSpacing: -0.6,
                    ),
                  ),
                  if (best != null) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        Text(
                          'Achieved ${AppFormatters.formatDate(best.date)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                        if (est1Rm != null)
                          Text(
                            '• Est. 1RM: $est1Rm',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onPrimaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          ProgressChart(
            records: chronological,
            exercise: exercise,
            preferredWeightUnit: unit,
          ),
          const SizedBox(height: 20),
          Text(
            'History (${records.length})',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          if (records.isEmpty)
            EmptyState(
              icon: Icons.history_rounded,
              title: 'No entries yet',
              message:
                  'Log your first ${exercise.name} PR to start charting progress.',
            )
          else
            ...records.map(
              (record) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: HistoryTile(
                  record: record,
                  exercise: exercise,
                  preferredWeightUnit: unit,
                  isBest: best?.id == record.id,
                  showExerciseName: false,
                  onEdit: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => LogPrScreen(existingRecord: record),
                      ),
                    );
                  },
                  onDelete: () => _confirmDeleteRecord(context, record),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

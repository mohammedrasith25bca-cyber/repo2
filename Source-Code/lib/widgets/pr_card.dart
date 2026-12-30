import 'package:material_ui/material_ui.dart';

import '../models/exercise.dart';
import '../providers/pr_provider.dart';
import '../utils/calculators.dart';
import '../utils/formatters.dart';
import 'unit_badge.dart';

/// Card presenting an exercise with its best personal record and date achieved.
class PrCard extends StatelessWidget {
  const PrCard({
    super.key,
    required this.summary,
    required this.preferredWeightUnit,
    required this.onTap,
    this.onLog,
  });

  final ExercisePrSummary summary;
  final String preferredWeightUnit;
  final VoidCallback onTap;
  final VoidCallback? onLog;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final exercise = summary.exercise;
    final best = summary.bestRecord;
    final previous = summary.previousRecord;

    final formattedValue = best != null
        ? AppFormatters.formatRecordValue(
            best,
            exercise.metricType,
            preferredWeightUnit: preferredWeightUnit,
          )
        : null;

    final delta = (best != null && previous != null)
        ? AppCalculators.formatDelta(
            best,
            previous,
            exercise,
            preferredWeightUnit: preferredWeightUnit,
          )
        : null;

    String? est1RmLabel;
    if (best != null &&
        exercise.metricType == MetricType.weight &&
        (best.reps ?? 1) > 1) {
      final converted = AppFormatters.convertWeight(
        best.value,
        best.unit,
        preferredWeightUnit,
      );
      final est = AppCalculators.estimatedOneRepMax(converted, best.reps);
      est1RmLabel =
          'Est. 1RM: ${AppFormatters.formatNumber(est)} $preferredWeightUnit';
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: best != null
                      ? scheme.primaryContainer
                      : scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  exercise.category.icon,
                  color: best != null
                      ? scheme.onPrimaryContainer
                      : scheme.onSurfaceVariant,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            exercise.name,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (formattedValue != null && best != null) ...[
                      Text(
                        formattedValue,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: scheme.primary,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 13,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Achieved ${AppFormatters.formatDate(best.date)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      Text(
                        'No record yet',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Tap to log your first ${exercise.recordType.label.toLowerCase()} PR',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        UnitBadge(
                          label: exercise.recordType.label,
                          backgroundColor: scheme.surfaceContainerHighest,
                          foregroundColor: scheme.onSurfaceVariant,
                        ),
                        if (delta != null)
                          UnitBadge(
                            label: delta,
                            icon: Icons.trending_up_rounded,
                            backgroundColor: scheme.tertiaryContainer,
                            foregroundColor: scheme.onTertiaryContainer,
                          ),
                        if (est1RmLabel != null)
                          UnitBadge(
                            label: est1RmLabel,
                            backgroundColor: scheme.secondaryContainer,
                            foregroundColor: scheme.onSecondaryContainer,
                          ),
                        if (best != null)
                          UnitBadge(
                            label:
                                '${summary.totalEntries} ${summary.totalEntries == 1 ? 'log' : 'logs'}',
                            backgroundColor: scheme.surfaceContainerHighest,
                            foregroundColor: scheme.onSurfaceVariant,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              if (best == null && onLog != null)
                TextButton.icon(
                  onPressed: onLog,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Log'),
                )
              else
                Icon(
                  Icons.chevron_right_rounded,
                  color: scheme.onSurfaceVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

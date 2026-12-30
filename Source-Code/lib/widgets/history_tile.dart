import 'package:material_ui/material_ui.dart';

import '../models/exercise.dart';
import '../models/personal_record.dart';
import '../utils/calculators.dart';
import '../utils/formatters.dart';
import 'unit_badge.dart';

/// Compact tile displaying a single personal record entry in history or details.
class HistoryTile extends StatelessWidget {
  const HistoryTile({
    super.key,
    required this.record,
    required this.exercise,
    required this.preferredWeightUnit,
    this.isBest = false,
    this.showExerciseName = true,
    this.onEdit,
    this.onDelete,
  });

  final PersonalRecord record;
  final Exercise exercise;
  final String preferredWeightUnit;
  final bool isBest;
  final bool showExerciseName;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final formattedValue = AppFormatters.formatRecordValue(
      record,
      exercise.metricType,
      preferredWeightUnit: preferredWeightUnit,
    );

    String? est1Rm;
    if (exercise.metricType == MetricType.weight && (record.reps ?? 1) > 1) {
      final converted = AppFormatters.convertWeight(
        record.value,
        record.unit,
        preferredWeightUnit,
      );
      final est = AppCalculators.estimatedOneRepMax(converted, record.reps);
      est1Rm =
          'Est. 1RM ${AppFormatters.formatNumber(est)} $preferredWeightUnit';
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isBest
                      ? scheme.secondaryContainer
                      : scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isBest ? Icons.emoji_events_rounded : exercise.category.icon,
                  size: 20,
                  color: isBest
                      ? scheme.onSecondaryContainer
                      : scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            showExerciseName
                                ? exercise.name
                                : AppFormatters.formatDate(record.date),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isBest)
                          UnitBadge(
                            label: 'BEST',
                            icon: Icons.star_rounded,
                            backgroundColor: scheme.secondaryContainer,
                            foregroundColor: scheme.onSecondaryContainer,
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          formattedValue,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: scheme.primary,
                          ),
                        ),
                        if (est1Rm != null)
                          Text(
                            est1Rm,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        if (showExerciseName)
                          Text(
                            '• ${AppFormatters.formatDate(record.date)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                    if (record.notes != null && record.notes!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        record.notes!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (onEdit != null || onDelete != null)
                PopupMenuButton<String>(
                  tooltip: 'Record actions',
                  onSelected: (value) {
                    if (value == 'edit') onEdit?.call();
                    if (value == 'delete') onDelete?.call();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined, size: 18),
                          SizedBox(width: 8),
                          Text('Edit'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline_rounded, size: 18),
                          SizedBox(width: 8),
                          Text('Delete'),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

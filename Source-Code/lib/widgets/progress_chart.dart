import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../models/exercise.dart';
import '../models/personal_record.dart';
import '../utils/calculators.dart';
import '../utils/formatters.dart';

/// Line chart showing the progression of an exercise's records over time.
class ProgressChart extends StatelessWidget {
  const ProgressChart({
    super.key,
    required this.records,
    required this.exercise,
    required this.preferredWeightUnit,
  });

  /// Records sorted chronologically (oldest -> newest).
  final List<PersonalRecord> records;
  final Exercise exercise;
  final String preferredWeightUnit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (records.length < 2) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Icon(Icons.show_chart_rounded, color: scheme.onSurfaceVariant),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Log at least 2 records to unlock the progression chart.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final scores = records
        .map(
          (record) => AppCalculators.normalizedScore(
            record,
            exercise,
            preferredWeightUnit: preferredWeightUnit,
          ),
        )
        .toList();
    final rawMin = scores.reduce(math.min);
    final rawMax = scores.reduce(math.max);
    final displayUnit = switch (exercise.metricType) {
      MetricType.weight => preferredWeightUnit,
      MetricType.reps => 'reps',
      MetricType.time => 'sec',
      MetricType.distance => records.last.unit,
    };
    final minLabel = AppFormatters.formatScore(
      exercise.metricType == MetricType.distance
          ? records[scores.indexOf(rawMin)].value
          : rawMin,
      exercise.metricType,
      unit: exercise.metricType == MetricType.distance
          ? records[scores.indexOf(rawMin)].unit
          : displayUnit,
    );
    final maxLabel = AppFormatters.formatScore(
      exercise.metricType == MetricType.distance
          ? records[scores.indexOf(rawMax)].value
          : rawMax,
      exercise.metricType,
      unit: exercise.metricType == MetricType.distance
          ? records[scores.indexOf(rawMax)].unit
          : displayUnit,
    );

    // Plot faster times higher so improvement consistently moves upward.
    final chartScores = exercise.lowerIsBetter
        ? scores.map((score) => -score).toList()
        : scores;
    final chartMin = chartScores.reduce(math.min);
    final chartMax = chartScores.reduce(math.max);
    final padding = math.max(
      (chartMax - chartMin) * 0.15,
      math.max(chartMax.abs() * 0.05, 1),
    );
    final minY = chartMin - padding;
    final maxY = chartMax + padding;
    final topLabel = exercise.lowerIsBetter ? minLabel : maxLabel;
    final bottomLabel = exercise.lowerIsBetter ? maxLabel : minLabel;
    final chartDescription =
        StringBuffer(
            'Progression chart for ${exercise.name}. ${records.length} entries, ',
          )
          ..write(
            'from ${AppFormatters.formatRecordValue(records.first, exercise.metricType, preferredWeightUnit: preferredWeightUnit)} on ${AppFormatters.formatDate(records.first.date)} ',
          )
          ..write(
            'to ${AppFormatters.formatRecordValue(records.last, exercise.metricType, preferredWeightUnit: preferredWeightUnit)} on ${AppFormatters.formatDate(records.last.date)}. ',
          )
          ..write(
            exercise.lowerIsBetter ? 'Lower is better.' : 'Higher is better.',
          );

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Progression',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Text(
                  exercise.lowerIsBetter
                      ? 'Lower is faster'
                      : 'Higher is stronger',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 190,
              child: Row(
                children: [
                  SizedBox(
                    width: 60,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          topLabel,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          bottomLabel,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Semantics(
                      container: true,
                      label: chartDescription.toString(),
                      child: LineChart(
                        LineChartData(
                          minX: 0,
                          maxX: (records.length - 1).toDouble(),
                          minY: minY,
                          maxY: maxY,
                          gridData: FlGridData(
                            show: true,
                            drawVerticalLine: false,
                            getDrawingHorizontalLine: (_) => FlLine(
                              color: scheme.outlineVariant.withValues(
                                alpha: 0.5,
                              ),
                            ),
                          ),
                          borderData: FlBorderData(show: false),
                          titlesData: FlTitlesData(
                            leftTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 30,
                                interval: (records.length - 1).toDouble(),
                                getTitlesWidget: (value, meta) {
                                  final index = value.round();
                                  if (index < 0 ||
                                      index >= records.length ||
                                      (index != 0 &&
                                          index != records.length - 1)) {
                                    return const SizedBox.shrink();
                                  }
                                  return SideTitleWidget(
                                    meta: meta,
                                    child: Text(
                                      AppFormatters.formatMonthDay(
                                        records[index].date,
                                      ),
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          lineBarsData: [
                            LineChartBarData(
                              spots: chartScores
                                  .asMap()
                                  .entries
                                  .map(
                                    (entry) => FlSpot(
                                      entry.key.toDouble(),
                                      entry.value,
                                    ),
                                  )
                                  .toList(),
                              isCurved: true,
                              color: scheme.primary,
                              barWidth: 3,
                              dotData: FlDotData(
                                show: true,
                                getDotPainter: (spot, percent, bar, index) =>
                                    FlDotCirclePainter(
                                      radius: 4,
                                      color: scheme.primary,
                                      strokeWidth: 2,
                                      strokeColor: scheme.surface,
                                    ),
                              ),
                              belowBarData: BarAreaData(
                                show: true,
                                color: scheme.primary.withValues(alpha: 0.12),
                              ),
                            ),
                          ],
                          lineTouchData: LineTouchData(
                            touchTooltipData: LineTouchTooltipData(
                              getTooltipItems: (touchedSpots) => touchedSpots.map((
                                spot,
                              ) {
                                final record = records[spot.spotIndex];
                                final value = AppFormatters.formatScore(
                                  exercise.metricType == MetricType.distance
                                      ? record.value
                                      : scores[spot.spotIndex],
                                  exercise.metricType,
                                  unit:
                                      exercise.metricType == MetricType.distance
                                      ? record.unit
                                      : displayUnit,
                                );
                                return LineTooltipItem(
                                  '$value\n${AppFormatters.formatDate(record.date)}',
                                  TextStyle(
                                    color: scheme.onInverseSurface,
                                    fontWeight: FontWeight.w600,
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

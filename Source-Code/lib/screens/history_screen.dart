import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/exercise.dart';
import '../models/personal_record.dart';
import '../providers/pr_provider.dart';
import '../providers/settings_provider.dart';
import '../utils/formatters.dart';
import '../widgets/empty_state.dart';
import '../widgets/history_tile.dart';
import 'log_pr_screen.dart';

/// Chronological timeline of all personal records grouped by month.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  final Set<RecordType> _selectedRecordTypes = {};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _deleteWithUndo(PersonalRecord record) async {
    final prProvider = context.read<PrProvider>();
    final removed = await prProvider.deleteRecord(record.id);
    if (!mounted) return;
    if (removed == null) {
      final error = prProvider.errorMessage;
      if (error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error)),
        );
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

  @override
  Widget build(BuildContext context) {
    final prProvider = context.watch<PrProvider>();
    final unit = context.watch<SettingsProvider>().preferredWeightUnit;
    final scaledLabelSize = MediaQuery.textScalerOf(context).scale(12);
    final recordTypeFilterHeight =
        math.max(48.0, scaledLabelSize + 28).toDouble();
    final history = prProvider.getSortedHistory(
      query: _query,
      recordTypes: _selectedRecordTypes,
    );

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    // The records are newest-first, so month groups retain descending order.
    final grouped = <DateTime, List<PersonalRecord>>{};
    for (final rec in history) {
      final month = DateTime(rec.date.year, rec.date.month);
      grouped.putIfAbsent(month, () => []).add(rec);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _query = val),
              decoration: InputDecoration(
                hintText: 'Search by exercise name...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close_rounded),
                      )
                    : null,
              ),
            ),
          ),
          SizedBox(
            height: recordTypeFilterHeight,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: const Text('All types'),
                    selected: _selectedRecordTypes.isEmpty,
                    onSelected: (_) {
                      setState(() => _selectedRecordTypes.clear());
                    },
                  ),
                ),
                ...RecordType.values.map(
                  (recordType) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(recordType.label),
                      selected: _selectedRecordTypes.contains(recordType),
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            _selectedRecordTypes.add(recordType);
                          } else {
                            _selectedRecordTypes.remove(recordType);
                          }
                        });
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: history.isEmpty
                ? EmptyState(
                    icon: Icons.history_rounded,
                    title: prProvider.totalPrCount == 0
                        ? 'Your PR log is empty'
                        : 'No matching entries',
                    message: prProvider.totalPrCount == 0
                        ? 'Every personal record you save will appear here by date.'
                        : 'Try another exercise name or note keyword.',
                    actionLabel: prProvider.totalPrCount == 0
                        ? 'Add your first record'
                        : null,
                    onAction: prProvider.totalPrCount == 0
                        ? () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const LogPrScreen(),
                              ),
                            );
                          }
                        : null,
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                    children: grouped.entries.map((entry) {
                      final records = entry.value;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(2, 16, 2, 10),
                            child: Wrap(
                              spacing: 10,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  AppFormatters.formatMonthYear(entry.key),
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    '${records.length} ${records.length == 1 ? 'entry' : 'entries'}',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ...List.generate(records.length, (index) {
                            final record = records[index];
                            final exercise =
                                prProvider.exerciseById(record.exerciseId);
                            if (exercise == null) {
                              return const SizedBox.shrink();
                            }
                            final best = prProvider.bestRecordForExercise(
                              exercise.id,
                              preferredWeightUnit: unit,
                            );
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: IntrinsicHeight(
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    SizedBox(
                                      width: 28,
                                      child: Column(
                                        children: [
                                          const SizedBox(height: 18),
                                          Container(
                                            width: 9,
                                            height: 9,
                                            decoration: BoxDecoration(
                                              color: scheme.primary,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          Expanded(
                                            child: Container(
                                              width: 2,
                                              color: index == records.length - 1
                                                  ? Colors.transparent
                                                  : scheme.outlineVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      child: HistoryTile(
                                        record: record,
                                        exercise: exercise,
                                        preferredWeightUnit: unit,
                                        isBest: best?.id == record.id,
                                        onEdit: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute<void>(
                                              builder: (_) => LogPrScreen(
                                                existingRecord: record,
                                              ),
                                            ),
                                          );
                                        },
                                        onDelete: () =>
                                            _deleteWithUndo(record),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ],
                      );
                    }).toList(),
                  ),
          ),
        ],
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/pr_provider.dart';
import '../providers/settings_provider.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import '../widgets/category_chip_bar.dart';
import '../widgets/empty_state.dart';
import '../widgets/pr_card.dart';
import '../widgets/stat_summary_card.dart';
import 'exercise_detail_screen.dart';
import 'exercises_screen.dart';
import 'log_pr_screen.dart';

/// Main dashboard showing quick stats, filters, and each exercise's best PR.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prProvider = context.watch<PrProvider>();
    final settings = context.watch<SettingsProvider>();
    final unit = settings.preferredWeightUnit;
    final summaries = prProvider.getFilteredSummaries(
      preferredWeightUnit: unit,
      includeUnlogged: true,
    );
    final latest = prProvider.latestRecord;

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.emoji_events_rounded,
                size: 20,
                color: scheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 10),
            const Text(AppConstants.appName),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Exercise library',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ExercisesScreen(),
                ),
              );
            },
            icon: const Icon(Icons.fitness_center_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: prProvider.refresh,
        child: CustomScrollView(
          slivers: [
            if (prProvider.isLoading)
              const SliverToBoxAdapter(
                child: LinearProgressIndicator(minHeight: 2),
              ),
            if (prProvider.hasError)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: Card(
                    color: scheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            color: scheme.onErrorContainer,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              prProvider.errorMessage ?? 'Something went wrong.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onErrorContainer,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: prProvider.refresh,
                            child: const Text('Retry'),
                          ),
                          IconButton(
                            tooltip: 'Dismiss error',
                            onPressed: prProvider.clearError,
                            icon: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: scheme.onErrorContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Text(
                  AppConstants.appTagline,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          // Stats row
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: StatSummaryCard(
                      label: 'Total Logs',
                      value: prProvider.totalPrCount.toString(),
                      icon: Icons.bolt_rounded,
                      accentColor: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StatSummaryCard(
                      label: 'Exercises',
                      value: prProvider.trackedExerciseCount.toString(),
                      icon: Icons.fitness_center_rounded,
                      accentColor: scheme.secondary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StatSummaryCard(
                      label: 'This Month',
                      value: prProvider.prsThisMonthCount.toString(),
                      icon: Icons.calendar_today_rounded,
                      accentColor: scheme.tertiary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (latest != null) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: _LatestPrBanner(
                  exerciseName:
                      prProvider.exerciseById(latest.exerciseId)?.name ??
                          'Workout',
                  dateLabel: AppFormatters.formatRelativeDate(latest.date),
                  valueLabel: () {
                    final ex = prProvider.exerciseById(latest.exerciseId);
                    if (ex == null) return '';
                    return AppFormatters.formatRecordValue(
                      latest,
                      ex.metricType,
                      preferredWeightUnit: unit,
                    );
                  }(),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ExerciseDetailScreen(
                          exerciseId: latest.exerciseId,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
          // Search field
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
              child: TextField(
                controller: _searchController,
                onChanged: prProvider.setSearchQuery,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search exercises or categories...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: prProvider.searchQuery.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            prProvider.setSearchQuery('');
                          },
                          icon: const Icon(Icons.close_rounded),
                        )
                      : null,
                ),
              ),
            ),
          ),
          // Category filter bar
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: CategoryChipBar(
                selectedCategory: prProvider.selectedCategory,
                onSelected: prProvider.setCategoryFilter,
              ),
            ),
          ),
          // Section heading
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Best Personal Records',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (prProvider.selectedCategory != null ||
                      prProvider.searchQuery.isNotEmpty)
                    TextButton(
                      onPressed: () {
                        _searchController.clear();
                        prProvider.clearFilters();
                      },
                      child: const Text('Reset'),
                    ),
                ],
              ),
            ),
          ),
          if (prProvider.totalPrCount == 0 &&
              prProvider.selectedCategory == null &&
              prProvider.searchQuery.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: Icons.emoji_events_outlined,
                title: 'Start your PR Book',
                message:
                    'Every milestone counts. Log your first lift, rep max, distance, or run time to start tracking progress.',
                actionLabel: 'Add your first record',
                onAction: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const LogPrScreen(),
                    ),
                  );
                },
              ),
            )
          else if (summaries.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: Icons.search_off_rounded,
                title: 'No matching exercises',
                message: 'Try adjusting your search or category filter.',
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
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
              sliver: SliverList.separated(
                itemCount: summaries.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final summary = summaries[index];
                  return PrCard(
                    summary: summary,
                    preferredWeightUnit: unit,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ExerciseDetailScreen(
                            exerciseId: summary.exercise.id,
                          ),
                        ),
                      );
                    },
                    onLog: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => LogPrScreen(
                            initialExerciseId: summary.exercise.id,
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LatestPrBanner extends StatelessWidget {
  const _LatestPrBanner({
    required this.exerciseName,
    required this.valueLabel,
    required this.dateLabel,
    required this.onTap,
  });

  final String exerciseName;
  final String valueLabel;
  final String dateLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      color: scheme.primaryContainer.withValues(alpha: 0.55),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(
                Icons.local_fire_department_rounded,
                color: scheme.onPrimaryContainer,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Latest entry • $dateLabel',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onPrimaryContainer.withValues(alpha: 0.8),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '$exerciseName — $valueLabel',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_rounded,
                size: 18,
                color: scheme.onPrimaryContainer,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

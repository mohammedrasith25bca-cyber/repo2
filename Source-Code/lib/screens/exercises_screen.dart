import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/exercise.dart';
import '../providers/pr_provider.dart';
import '../providers/settings_provider.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import '../widgets/category_chip_bar.dart';
import '../widgets/empty_state.dart';
import '../widgets/unit_badge.dart';
import 'exercise_detail_screen.dart';

/// Browse, filter, and create custom workout exercises.
class ExercisesScreen extends StatefulWidget {
  const ExercisesScreen({super.key});

  @override
  State<ExercisesScreen> createState() => _ExercisesScreenState();
}

class _ExercisesScreenState extends State<ExercisesScreen> {
  final TextEditingController _searchController = TextEditingController();
  ExerciseCategory? _selectedCategory;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _showAddExerciseDialog() async {
    final nameController = TextEditingController();
    var category = ExerciseCategory.chest;
    var recordType = RecordType.weight;
    var distanceUnit = 'km';
    final formKey = GlobalKey<FormState>();

    final created = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('New Exercise'),
              content: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: nameController,
                        autofocus: true,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Exercise name',
                          hintText: 'e.g., Bulgarian Split Squat',
                        ),
                        validator: (val) => AppValidators.validateExerciseName(
                          val,
                          existingNames: context
                              .read<PrProvider>()
                              .exercises
                              .map((e) => e.name),
                        ),
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<ExerciseCategory>(
                        initialValue: category,
                        decoration: const InputDecoration(
                          labelText: 'Category',
                        ),
                        items: ExerciseCategory.values
                            .map(
                              (c) => DropdownMenuItem(
                                value: c,
                                child: Text(c.label),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() => category = val);
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<RecordType>(
                        initialValue: recordType,
                        decoration: const InputDecoration(
                          labelText: 'Record type',
                        ),
                        items: RecordType.values
                            .map(
                              (type) => DropdownMenuItem(
                                value: type,
                                child: Text(type.label),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() => recordType = val);
                          }
                        },
                      ),
                      if (recordType == RecordType.distance) ...[
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          initialValue: distanceUnit,
                          decoration: const InputDecoration(
                            labelText: 'Default distance unit',
                          ),
                          items: const [
                            DropdownMenuItem(value: 'km', child: Text('km')),
                            DropdownMenuItem(value: 'mi', child: Text('mi')),
                            DropdownMenuItem(value: 'm', child: Text('m')),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() => distanceUnit = val);
                            }
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    if (formKey.currentState?.validate() ?? false) {
                      Navigator.of(dialogContext).pop(true);
                    }
                  },
                  child: const Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );

    if (created == true && mounted) {
      final prProvider = context.read<PrProvider>();
      final defaultUnit = switch (recordType) {
        RecordType.weight => null,
        RecordType.reps => 'reps',
        RecordType.fastestTime => 'sec',
        RecordType.longestDuration => 'sec',
        RecordType.distance => distanceUnit,
      };
      try {
        final added = await prProvider.addExercise(
          name: nameController.text,
          category: category,
          recordType: recordType,
          defaultUnit: defaultUnit,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Added "${added.name}".')),
          );
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                prProvider.errorMessage ?? 'Could not add exercise: $error',
              ),
            ),
          );
        }
      }
    }
    nameController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prProvider = context.watch<PrProvider>();
    final unit = context.watch<SettingsProvider>().preferredWeightUnit;
    final exercises = prProvider.getFilteredExercises(
      category: _selectedCategory,
      query: _query,
    );
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Exercises'),
        actions: [
          IconButton(
            tooltip: 'Add custom exercise',
            onPressed: _showAddExerciseDialog,
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _query = val),
              decoration: InputDecoration(
                hintText: 'Search exercise library...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear',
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
          CategoryChipBar(
            selectedCategory: _selectedCategory,
            onSelected: (cat) => setState(() => _selectedCategory = cat),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: exercises.isEmpty
                ? EmptyState(
                    icon: Icons.fitness_center_outlined,
                    title: 'No exercises found',
                    message:
                        'Create a custom exercise to start tracking any movement.',
                    actionLabel: 'New Exercise',
                    onAction: _showAddExerciseDialog,
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                    itemCount: exercises.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final exercise = exercises[index];
                      final count =
                          prProvider.recordsForExercise(exercise.id).length;
                      final best = prProvider.bestRecordForExercise(
                        exercise.id,
                        preferredWeightUnit: unit,
                      );

                      return Card(
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ExerciseDetailScreen(
                                  exerciseId: exercise.id,
                                ),
                              ),
                            );
                          },
                          leading: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              exercise.category.icon,
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                          title: Text(
                            exercise.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                UnitBadge(
                                  label: exercise.category.label,
                                  backgroundColor:
                                      scheme.surfaceContainerHighest,
                                  foregroundColor: scheme.onSurfaceVariant,
                                ),
                                UnitBadge(
                                  label: exercise.recordType.label,
                                  backgroundColor:
                                      scheme.surfaceContainerHighest,
                                  foregroundColor: scheme.onSurfaceVariant,
                                ),
                                if (exercise.isCustom)
                                  UnitBadge(
                                    label: 'Custom',
                                    backgroundColor: scheme.tertiaryContainer,
                                    foregroundColor:
                                        scheme.onTertiaryContainer,
                                  ),
                              ],
                            ),
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (best != null)
                                Text(
                                  AppFormatters.formatRecordValue(
                                    best,
                                    exercise.metricType,
                                    preferredWeightUnit: unit,
                                  ),
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: scheme.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                )
                              else
                                Text(
                                  'No PR',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              Text(
                                '$count ${count == 1 ? 'log' : 'logs'}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/exercise.dart';

/// Horizontal scrollable Material 3 filter chip bar for exercise categories.
class CategoryChipBar extends StatelessWidget {
  const CategoryChipBar({
    super.key,
    required this.selectedCategory,
    required this.onSelected,
  });

  final ExerciseCategory? selectedCategory;
  final ValueChanged<ExerciseCategory?> onSelected;

  @override
  Widget build(BuildContext context) {
    final scaledLabelSize = MediaQuery.textScalerOf(context).scale(12);
    final railHeight = math.max(48.0, scaledLabelSize + 28).toDouble();

    return SizedBox(
      height: railHeight,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: const Text('All'),
              selected: selectedCategory == null,
              onSelected: (_) => onSelected(null),
            ),
          ),
          ...ExerciseCategory.values.map(
            (category) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                avatar: Icon(category.icon, size: 16),
                label: Text(category.label),
                selected: selectedCategory == category,
                onSelected: (selected) {
                  onSelected(selected ? category : null);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

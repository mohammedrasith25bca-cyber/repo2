import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/exercise.dart';
import '../models/personal_record.dart';
import '../providers/pr_provider.dart';
import '../providers/settings_provider.dart';
import '../utils/calculators.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';

/// Form screen for logging a new personal record or editing an existing one.
class LogPrScreen extends StatefulWidget {
  const LogPrScreen({
    super.key,
    this.initialExerciseId,
    this.existingRecord,
  });

  final String? initialExerciseId;
  final PersonalRecord? existingRecord;

  @override
  State<LogPrScreen> createState() => _LogPrScreenState();
}

class _LogPrScreenState extends State<LogPrScreen> {
  final _formKey = GlobalKey<FormState>();
  final _valueController = TextEditingController();
  final _repsController = TextEditingController();
  final _notesController = TextEditingController();
  final _exerciseNameController = TextEditingController();

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  String? _selectedExerciseId;
  String _unit = 'kg';
  DateTime _selectedDate = _today();
  bool _initialized = false;
  bool _saving = false;

  bool get _isEditing => widget.existingRecord != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final prProvider = context.read<PrProvider>();
    final preferredUnit = context.read<SettingsProvider>().preferredWeightUnit;

    if (widget.existingRecord != null) {
      final rec = widget.existingRecord!;
      _selectedExerciseId = rec.exerciseId;
      _unit = rec.unit;
      _selectedDate = rec.date;
      _notesController.text = rec.notes ?? '';
      if (rec.reps != null) {
        _repsController.text = rec.reps.toString();
      }
      final ex = prProvider.exerciseById(rec.exerciseId);
      if (ex?.metricType == MetricType.time) {
        _unit = 'sec';
        _valueController.text = AppFormatters.formatHms(
          AppFormatters.convertTimeToSeconds(rec.value, rec.unit),
        );
      } else if (ex?.metricType == MetricType.distance) {
        final kmValue = switch (rec.unit) {
          'mi' => rec.value * 1.609344,
          'm' => rec.value / 1000.0,
          _ => rec.value,
        };
        _unit = 'km';
        _valueController.text = AppFormatters.formatNumber(
          kmValue,
          decimals: 2,
        );
      } else {
        _valueController.text = AppFormatters.formatNumber(
          rec.value,
          decimals: 1,
        );
      }
    } else {
      final exercises = prProvider.exercises;
      if (widget.initialExerciseId != null &&
          exercises.any((e) => e.id == widget.initialExerciseId)) {
        _selectedExerciseId = widget.initialExerciseId;
      } else if (exercises.isNotEmpty) {
        _selectedExerciseId = exercises.first.id;
      }
      final ex = _selectedExerciseId != null
          ? prProvider.exerciseById(_selectedExerciseId!)
          : null;
      _unit = _defaultUnitFor(ex, preferredUnit);
      if (ex?.metricType == MetricType.weight) {
        _repsController.text = '1';
      }
    }
  }

  String _defaultUnitFor(Exercise? exercise, String preferredWeightUnit) {
    if (exercise == null) return preferredWeightUnit;
    return switch (exercise.metricType) {
      MetricType.weight => preferredWeightUnit,
      MetricType.reps => 'reps',
      MetricType.time => 'sec',
      MetricType.distance => 'km',
    };
  }

  @override
  void dispose() {
    _valueController.dispose();
    _repsController.dispose();
    _notesController.dispose();
    _exerciseNameController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initial = _selectedDate.isAfter(today) ? today : _selectedDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: today,
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  String? _computeLive1Rm(Exercise? exercise) {
    if (exercise?.metricType != MetricType.weight) return null;
    final weight = double.tryParse(_valueController.text.trim());
    final reps = int.tryParse(_repsController.text.trim());
    if (weight == null || weight <= 0 || reps == null || reps <= 1) {
      return null;
    }
    final est = AppCalculators.estimatedOneRepMax(weight, reps);
    return '${AppFormatters.formatNumber(est)} $_unit';
  }

  Future<void> _createNewExercise() async {
    _exerciseNameController.clear();
    final dialogFormKey = GlobalKey<FormState>();
    var category = ExerciseCategory.chest;
    var recordType = RecordType.weight;
    var distanceUnit = 'km';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('New Exercise'),
              content: Form(
                key: dialogFormKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _exerciseNameController,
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
                          items: AppConstants.distanceUnits
                              .map(
                                (u) => DropdownMenuItem(
                                  value: u,
                                  child: Text(u),
                                ),
                              )
                              .toList(),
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
                    if (dialogFormKey.currentState?.validate() ?? false) {
                      Navigator.of(dialogContext).pop(true);
                    }
                  },
                  child: const Text('Create'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed == true && mounted) {
      final prProvider = context.read<PrProvider>();
      final preferredUnit =
          context.read<SettingsProvider>().preferredWeightUnit;
      final defaultUnit = switch (recordType) {
        RecordType.weight => null,
        RecordType.reps => 'reps',
        RecordType.fastestTime => 'sec',
        RecordType.longestDuration => 'sec',
        RecordType.distance => distanceUnit,
      };
      try {
        final created = await prProvider.addExercise(
          name: _exerciseNameController.text,
          category: category,
          recordType: recordType,
          defaultUnit: defaultUnit,
        );
        if (!mounted) return;
        setState(() {
          _selectedExerciseId = created.id;
          _unit = _defaultUnitFor(created, preferredUnit);
          _valueController.clear();
          if (created.metricType == MetricType.weight) {
            _repsController.text = '1';
          } else {
            _repsController.clear();
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Created "${created.name}".')),
        );
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              prProvider.errorMessage ?? 'Could not create exercise.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final dateError = AppValidators.validateDateNotFuture(_selectedDate);
    if (dateError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(dateError)),
      );
      return;
    }
    final prProvider = context.read<PrProvider>();
    final preferredUnit = context.read<SettingsProvider>().preferredWeightUnit;
    final exerciseId = _selectedExerciseId;
    if (exerciseId == null) return;
    final exercise = prProvider.exerciseById(exerciseId);
    if (exercise == null) return;

    double parsedValue;
    if (exercise.metricType == MetricType.time) {
      final secs = AppFormatters.parseHmsToSeconds(_valueController.text);
      if (secs == null) return;
      parsedValue = secs;
    } else if (exercise.metricType == MetricType.reps) {
      final repVal = int.tryParse(_valueController.text.trim());
      if (repVal == null || repVal <= 0) return;
      parsedValue = repVal.toDouble();
    } else {
      final numVal = double.tryParse(_valueController.text.trim());
      if (numVal == null || numVal <= 0) return;
      parsedValue = numVal;
    }

    final effectiveUnit = switch (exercise.metricType) {
      MetricType.distance => 'km',
      MetricType.time => 'sec',
      _ => _unit,
    };

    int? parsedReps;
    if (exercise.metricType == MetricType.weight) {
      final rawReps = _repsController.text.trim();
      if (rawReps.isNotEmpty) {
        parsedReps = int.tryParse(rawReps);
      }
    }

    setState(() => _saving = true);

    if (_isEditing) {
      final existing = widget.existingRecord!;
      final updated = existing.copyWith(
        exerciseId: exerciseId,
        value: parsedValue,
        reps: parsedReps,
        clearReps: parsedReps == null,
        unit: effectiveUnit,
        date: DateTime(
          _selectedDate.year,
          _selectedDate.month,
          _selectedDate.day,
        ),
        notes: _notesController.text.trim(),
        clearNotes: _notesController.text.trim().isEmpty,
      );
      await prProvider.updateRecord(updated);
      if (mounted) {
        setState(() => _saving = false);
        if (prProvider.hasError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                prProvider.errorMessage ?? 'Could not update record.',
              ),
            ),
          );
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Personal record updated.')),
        );
        Navigator.of(context).pop();
      }
    } else {
      final isNewBest = await prProvider.addRecord(
        exerciseId: exerciseId,
        value: parsedValue,
        reps: parsedReps,
        unit: effectiveUnit,
        date: _selectedDate,
        notes: _notesController.text,
        preferredWeightUnit: preferredUnit,
      );
      if (mounted) {
        setState(() => _saving = false);
        if (prProvider.hasError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                prProvider.errorMessage ?? 'Could not save record.',
              ),
            ),
          );
          return;
        }
        if (isNewBest) {
          await showDialog<void>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              icon: Icon(
                Icons.emoji_events_rounded,
                color: Theme.of(dialogContext).colorScheme.primary,
                size: 40,
              ),
              title: const Text('Congratulations!'),
              content: Text(
                'You set a new personal record for ${exercise.name}.',
              ),
              actions: [
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Awesome!'),
                ),
              ],
            ),
          );
          if (mounted) Navigator.of(context).pop();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Logged entry for ${exercise.name}.'),
            ),
          );
          Navigator.of(context).pop();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final prProvider = context.watch<PrProvider>();
    final preferredUnit = context.watch<SettingsProvider>().preferredWeightUnit;
    final exercises = prProvider.exercises;
    final selectedExercise = _selectedExerciseId != null
        ? prProvider.exerciseById(_selectedExerciseId!)
        : null;
    final live1Rm = _computeLive1Rm(selectedExercise);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit PR' : 'Log Personal Record'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            DropdownButtonFormField<String>(
              key: ValueKey(_selectedExerciseId),
              initialValue: _selectedExerciseId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Exercise',
                hintText: 'Select an exercise',
                prefixIcon: Icon(Icons.fitness_center_rounded),
              ),
              items: exercises
                  .map(
                    (ex) => DropdownMenuItem(
                      value: ex.id,
                      child: Text(
                        '${ex.name} (${ex.category.label})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (newId) {
                if (newId == null) return;
                final newEx = prProvider.exerciseById(newId);
                setState(() {
                  _selectedExerciseId = newId;
                  _unit = _defaultUnitFor(newEx, preferredUnit);
                  _valueController.clear();
                  if (newEx?.metricType == MetricType.weight) {
                    _repsController.text = '1';
                  } else {
                    _repsController.clear();
                  }
                });
              },
              validator: (val) =>
                  val == null ? 'Please select or create an exercise.' : null,
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _createNewExercise,
                icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                label: const Text('Create new exercise'),
              ),
            ),
            const SizedBox(height: 16),
            _buildValueSection(selectedExercise),
            if (live1Rm != null) ...[
              const SizedBox(height: 12),
              Card(
                color: scheme.secondaryContainer.withValues(alpha: 0.65),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.auto_graph_rounded,
                        color: scheme.onSecondaryContainer,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Estimated 1RM (Epley): ',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSecondaryContainer,
                        ),
                      ),
                      Text(
                        live1Rm,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: scheme.onSecondaryContainer,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(14),
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Date achieved',
                  prefixIcon: Icon(Icons.calendar_today_rounded),
                  suffixIcon: Icon(Icons.arrow_drop_down_rounded),
                ),
                child: Text(AppFormatters.formatDate(_selectedDate)),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _notesController,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
                hintText: 'e.g., Beltless, paused rep, felt strong',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(
                _isEditing ? 'Save Changes' : 'Save Personal Record',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildValueSection(Exercise? exercise) {
    final metricType = exercise?.metricType ?? MetricType.weight;

    if (metricType == MetricType.time) {
      final isFastest = exercise?.recordType == RecordType.fastestTime;
      return TextFormField(
        controller: _valueController,
        keyboardType: TextInputType.datetime,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9:]')),
        ],
        decoration: InputDecoration(
          labelText: isFastest
              ? 'Fastest time (h:mm:ss)'
              : 'Duration (h:mm:ss)',
          hintText: isFastest ? 'e.g., 0:24:12' : 'e.g., 0:02:30',
          helperText: 'Format: hours:minutes:seconds (e.g., 1:05:30)',
          prefixIcon: const Icon(Icons.timer_outlined),
        ),
        validator: AppValidators.validateTimeHms,
      );
    }

    if (metricType == MetricType.reps) {
      return TextFormField(
        controller: _valueController,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
        ],
        decoration: const InputDecoration(
          labelText: 'Reps (whole number)',
          hintText: 'e.g., 15',
          prefixIcon: Icon(Icons.repeat_rounded),
          suffixText: 'reps',
        ),
        validator: AppValidators.validateReps,
      );
    }

    if (metricType == MetricType.distance) {
      return TextFormField(
        controller: _valueController,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
        ],
        decoration: const InputDecoration(
          labelText: 'Distance (km)',
          hintText: 'e.g., 10.5',
          prefixIcon: Icon(Icons.straighten_rounded),
          suffixText: 'km',
        ),
        validator: AppValidators.validateDistanceKm,
      );
    }

    // Weight PR with kg / lb selector and optional whole-number reps
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                controller: _valueController,
                onChanged: (_) => setState(() {}),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                decoration: InputDecoration(
                  labelText: 'Weight ($_unit)',
                  hintText: _unit == 'kg' ? 'e.g., 100' : 'e.g., 225',
                  prefixIcon: const Icon(Icons.scale_rounded),
                  suffixText: _unit,
                ),
                validator: AppValidators.validateWeight,
              ),
            ),
            const SizedBox(width: 12),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'kg', label: Text('kg')),
                  ButtonSegment(value: 'lb', label: Text('lb')),
                ],
                selected: {
                  AppConstants.weightUnits.contains(_unit) ? _unit : 'kg',
                },
                onSelectionChanged: (selection) {
                  setState(() => _unit = selection.first);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _repsController,
          onChanged: (_) => setState(() {}),
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
          ],
          decoration: const InputDecoration(
            labelText: 'Reps (optional, whole number)',
            hintText: '1',
            prefixIcon: Icon(Icons.repeat_rounded),
          ),
          validator: (val) => AppValidators.validateReps(val, optional: true),
        ),
      ],
    );
  }
}

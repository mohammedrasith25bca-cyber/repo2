import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/pr_provider.dart';
import '../providers/settings_provider.dart';
import '../utils/constants.dart';

/// User preferences and local data management screen.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _savePreference(
    BuildContext context,
    String preference,
    Future<void> Function() save,
  ) async {
    try {
      await save();
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save $preference: $error')),
      );
    }
  }

  Future<void> _showExportDialog(BuildContext context) async {
    final json = context.read<PrProvider>().exportAsJson();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Export PR Data (JSON)'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(
              json,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: json));
              if (ctx.mounted) {
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('JSON copied to clipboard.')),
                );
              }
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Copy'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmClearAll(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear all records?'),
        content: const Text(
          'This removes every logged PR from local storage. Your exercise library will remain.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      final prProvider = context.read<PrProvider>();
      await prProvider.clearAllRecords();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            prProvider.errorMessage ?? 'All personal records cleared.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmLoadSample(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Load sample PRs?'),
        content: const Text(
          'This replaces your current PR logs with starter example records.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Load'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      final prProvider = context.read<PrProvider>();
      await prProvider.loadSampleData();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(prProvider.errorMessage ?? 'Sample PR data loaded.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final prProvider = context.watch<PrProvider>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _SectionLabel(label: 'Appearance'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Theme',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        avatar: const Icon(Icons.brightness_auto_rounded),
                        label: const Text('System'),
                        selected: settings.themeMode == ThemeMode.system,
                        onSelected: (selected) {
                          if (selected) {
                            _savePreference(
                              context,
                              'theme preference',
                              () => settings.setThemeMode(ThemeMode.system),
                            );
                          }
                        },
                      ),
                      ChoiceChip(
                        avatar: const Icon(Icons.light_mode_rounded),
                        label: const Text('Light'),
                        selected: settings.themeMode == ThemeMode.light,
                        onSelected: (selected) {
                          if (selected) {
                            _savePreference(
                              context,
                              'theme preference',
                              () => settings.setThemeMode(ThemeMode.light),
                            );
                          }
                        },
                      ),
                      ChoiceChip(
                        avatar: const Icon(Icons.dark_mode_rounded),
                        label: const Text('Dark'),
                        selected: settings.themeMode == ThemeMode.dark,
                        onSelected: (selected) {
                          if (selected) {
                            _savePreference(
                              context,
                              'theme preference',
                              () => settings.setThemeMode(ThemeMode.dark),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _SectionLabel(label: 'Units'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Preferred weight unit',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Existing weight PRs automatically convert for display.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<String>(
                      segments: [
                        ButtonSegment(
                          value: 'kg',
                          label: Semantics(
                            label: 'Kilograms',
                            child: Text('kg'),
                          ),
                        ),
                        ButtonSegment(
                          value: 'lb',
                          label: Semantics(
                            label: 'Pounds',
                            child: Text('lb'),
                          ),
                        ),
                      ],
                      selected: {settings.preferredWeightUnit},
                      onSelectionChanged: (selection) async {
                        await _savePreference(
                          context,
                          'weight unit preference',
                          () => settings.setPreferredWeightUnit(selection.first),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _SectionLabel(label: 'Data & Backup'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.download_rounded),
                  title: const Text('Export data as JSON'),
                  subtitle: Text(
                    '${prProvider.exercises.length} exercises • ${prProvider.totalPrCount} records',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _showExportDialog(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.restore_rounded),
                  title: const Text('Load sample PR data'),
                  subtitle: const Text('Restore starter lifts and milestones'),
                  onTap: () => _confirmLoadSample(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    Icons.delete_sweep_outlined,
                    color: scheme.error,
                  ),
                  title: Text(
                    'Clear all records',
                    style: TextStyle(color: scheme.error),
                  ),
                  subtitle: const Text('Keep exercises, remove all logged PRs'),
                  onTap: () => _confirmClearAll(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _SectionLabel(label: 'About'),
          Card(
            child: ListTile(
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.emoji_events_rounded,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              title: const Text(
                AppConstants.appName,
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Version 1.0.0 • Offline-first workout PR tracker',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

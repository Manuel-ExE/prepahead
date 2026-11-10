import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/profile_service.dart';

/// Export the app's SharedPreferences data (all profile progress,
/// attempts, profiles and the theme) as a JSON string the student can
/// copy somewhere safe, and restore it by pasting a backup back in.
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  static const _themeKey = 'cbt_theme';

  final TextEditingController _importController = TextEditingController();

  String _exportJson = '';

  @override
  void dispose() {
    _importController.dispose();
    super.dispose();
  }

  Future<void> _export() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = [...await ProfileService.profileKeys()];
    if (!keys.contains(_themeKey)) keys.add(_themeKey);

    final map = <String, Object?>{};
    for (final key in keys) {
      map[key] = prefs.get(key);
    }

    setState(() {
      _exportJson = const JsonEncoder.withIndent('  ').convert(map);
    });
  }

  Future<void> _copy() async {
    if (_exportJson.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: _exportJson));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied. Paste it somewhere safe.')),
    );
  }

  Future<void> _restore() async {
    final text = _importController.text.trim();
    Object? decoded;
    try {
      decoded = jsonDecode(text);
    } catch (_) {
      decoded = null;
    }
    if (decoded is! Map<String, dynamic>) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("That doesn't look like a valid backup.")),
      );
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    for (final entry in decoded.entries) {
      final key = entry.key;
      final value = entry.value;
      if (value is List) {
        await prefs.setStringList(key, value.map((e) => e.toString()).toList());
      } else if (value is bool) {
        await prefs.setBool(key, value);
      } else if (value is int) {
        await prefs.setInt(key, value);
      } else if (value is double) {
        await prefs.setDouble(key, value);
      } else if (value is String) {
        await prefs.setString(key, value);
      }
    }

    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Data restored')));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Backup & restore')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Export', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: _export,
                    icon: const Icon(Icons.ios_share),
                    label: const Text('Export data'),
                  ),
                  if (_exportJson.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 300),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.all(12),
                      child: SingleChildScrollView(
                        child: SelectableText(
                          _exportJson,
                          style: theme.textTheme.bodySmall!.copyWith(
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        tooltip: 'Copy',
                        onPressed: _copy,
                        icon: const Icon(Icons.copy),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Restore', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _importController,
                    maxLines: 6,
                    decoration: const InputDecoration(
                      labelText: 'Paste your backup JSON here',
                      border: OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _restore,
                    icon: const Icon(Icons.restore),
                    label: const Text('Restore data'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'The backup includes every profile\'s progress and attempt '
            'history, and stays on this device until you copy it '
            'somewhere safe yourself.',
            style: theme.textTheme.bodySmall!.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

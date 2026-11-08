import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/notification_service.dart';
import '../data/study_repository.dart';

/// Notification settings: master toggle, reminder time, categories and
/// quiet hours. Persisted in AppSettings; scheduled locally (offline-safe,
/// Android 8.0+ channels).
class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key, required this.repository});

  final StudyRepository repository;

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  bool _enabled = true;
  int _hour = 20;
  int _minute = 0;
  bool _quietHours = false;
  final Set<String> _categories = {
    'study_reminders',
    'progress',
    'revision',
  };
  bool _loaded = false;

  static const _key = 'notification_preferences';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final row =
        await (widget.repository.database.select(
              widget.repository.database.appSettings,
            )..where((t) => t.key.equals(_key)))
            .getSingleOrNull();
    if (row != null) {
      try {
        final decoded = jsonDecode(row.value);
        if (decoded is Map<String, dynamic>) {
          _enabled = decoded['enabled'] as bool? ?? true;
          _hour = (decoded['hour'] as num?)?.toInt() ?? 20;
          _minute = (decoded['minute'] as num?)?.toInt() ?? 0;
          _quietHours = decoded['quietHours'] as bool? ?? false;
          final cats = decoded['categories'];
          if (cats is List) {
            _categories
              ..clear()
              ..addAll(cats.whereType<String>());
          }
        }
      } on FormatException {
        // Keep defaults.
      }
    }
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _save() async {
    final value = jsonEncode({
      'enabled': _enabled,
      'hour': _hour,
      'minute': _minute,
      'quietHours': _quietHours,
      'categories': _categories.toList(),
    });
    await widget.repository.database
        .into(widget.repository.database.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: _key, value: value),
        );
    if (_enabled && _categories.contains('study_reminders')) {
      if (await NotificationService.instance.requestPermissions()) {
        await NotificationService.instance.scheduleDailyStudyReminder(
          hour: _hour,
          minute: _minute,
        );
      }
    } else {
      await NotificationService.instance.cancelAll();
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _hour, minute: _minute),
    );
    if (picked != null) {
      setState(() {
        _hour = picked.hour;
        _minute = picked.minute;
      });
      await _save();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          SwitchListTile(
            value: _enabled,
            onChanged: (v) => setState(() {
              _enabled = v;
              _save();
            }),
            title: const Text('Enable notifications'),
            subtitle: const Text('Works fully offline once scheduled'),
          ),
          const Divider(),
          ListTile(
            enabled: _enabled,
            leading: const Icon(Icons.alarm_rounded),
            title: const Text('Daily study reminder'),
            subtitle: Text(
              '${_hour.toString().padLeft(2, '0')}:${_minute.toString().padLeft(2, '0')}',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: _enabled ? _pickTime : null,
          ),
          SwitchListTile(
            value: _quietHours,
            onChanged: !_enabled
                ? null
                : (v) => setState(() {
                    _quietHours = v;
                    _save();
                  }),
            title: const Text('Quiet hours'),
            subtitle: const Text('No reminders between 22:00 and 07:00'),
          ),
          const Divider(),
          const Padding(
            padding: EdgeInsets.only(top: 8, bottom: 4),
            child: Text(
              'Categories',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
          ),
          for (final category in const [
            ('study_reminders', 'Study reminders'),
            ('progress', 'Progress summaries'),
            ('revision', 'Revision and weak-topic reminders'),
          ])
            CheckboxListTile(
              value: _categories.contains(category.$1),
              onChanged:
                  !_enabled
                      ? null
                      : (checked) => setState(() {
                          if (checked == true) {
                            _categories.add(category.$1);
                          } else {
                            _categories.remove(category.$1);
                          }
                          _save();
                        }),
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(category.$2),
            ),
        ],
      ),
    );
  }
}

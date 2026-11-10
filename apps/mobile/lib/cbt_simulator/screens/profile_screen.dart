import 'package:flutter/material.dart';

import '../services/gamification_service.dart';
import '../services/profile_service.dart';
import '../services/progress_service.dart';
import '../services/theme_service.dart';

/// Personalization: display name, avatar, daily study reminder, exam
/// date, appearance and profile management, plus a summary of level
/// and XP.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _nameController = TextEditingController();
  String _avatar = '🎓';
  bool _reminderEnabled = false;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 18, minute: 0);
  bool _loading = true;
  ProgressData? _progress;
  String? _examDate;
  List<StudentProfile> _profiles = [];
  StudentProfile? _activeProfile;

  static const List<String> _avatars = [
    '🎓',
    '🦅',
    '🦁',
    '🚀',
    '📚',
    '🧠',
    '⚡',
    '🌟',
    '🎯',
    '🏆',
    '🦉',
    '🔥',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final p = await ProgressService.load();
    final profiles = await ProfileService.listProfiles();
    final active = await ProfileService.activeProfile();
    if (!mounted) return;
    setState(() {
      _progress = p;
      _nameController.text = p.name;
      _avatar = p.avatar;
      _reminderEnabled = p.reminderEnabled;
      _reminderTime = TimeOfDay(hour: p.reminderHour, minute: p.reminderMinute);
      _examDate = p.examDate;
      _profiles = profiles;
      _activeProfile = active;
      _loading = false;
    });
  }

  Future<void> _save() async {
    await ProgressService.saveProfile(_nameController.text.trim(), _avatar);
    await ProgressService.saveReminder(
      _reminderEnabled,
      _reminderTime.hour,
      _reminderTime.minute,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Profile saved.')));
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTime,
    );
    if (picked != null) {
      setState(() => _reminderTime = picked);
    }
  }

  String _formatDate(String iso) {
    final d = DateTime.parse(iso);
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  Future<void> _pickExamDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _examDate != null ? DateTime.parse(_examDate!) : today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365 * 3)),
    );
    if (picked == null) return;
    final iso =
        '${picked.year.toString().padLeft(4, '0')}-'
        '${picked.month.toString().padLeft(2, '0')}-'
        '${picked.day.toString().padLeft(2, '0')}';
    await ProgressService.saveExamDate(iso);
    await _load();
  }

  Future<void> _clearExamDate() async {
    await ProgressService.saveExamDate(null);
    await _load();
  }

  Future<void> _switchTo(StudentProfile p) async {
    await ProfileService.switchProfile(p.id);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Switched to ${p.name}')));
    await _load();
  }

  Future<void> _addProfile() async {
    final nameController = TextEditingController();
    var avatar = _avatars.first;
    final created = await showDialog<bool>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, setDialogState) => AlertDialog(
                  title: const Text('Add profile'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: nameController,
                        autofocus: true,
                        decoration: const InputDecoration(
                          labelText: 'Name',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        children:
                            _avatars
                                .map(
                                  (a) => ChoiceChip(
                                    label: Text(
                                      a,
                                      style: const TextStyle(fontSize: 20),
                                    ),
                                    selected: avatar == a,
                                    onSelected:
                                        (_) => setDialogState(() => avatar = a),
                                  ),
                                )
                                .toList(),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Create'),
                    ),
                  ],
                ),
          ),
    );
    final name = nameController.text.trim();
    nameController.dispose();
    if (created != true || name.isEmpty || !mounted) return;
    await ProfileService.createProfile(name, avatar);
    await _load();
  }

  Future<void> _confirmDelete(StudentProfile p) async {
    if (_profiles.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('At least one profile must remain.')),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text('Delete ${p.name.isEmpty ? 'Student' : p.name}?'),
            content: const Text(
              'This removes the profile and its progress on this '
              'device. This cannot be undone.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    await ProfileService.deleteProfile(p.id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My profile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            tooltip: 'Save',
            onPressed: _save,
          ),
        ],
      ),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _levelCard(cs),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Personalization',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Text(
                                _avatar,
                                style: const TextStyle(fontSize: 40),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: TextField(
                                  controller: _nameController,
                                  decoration: const InputDecoration(
                                    labelText: 'Your name',
                                    hintText: 'How should we greet you?',
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            children:
                                _avatars
                                    .map(
                                      (a) => ChoiceChip(
                                        label: Text(
                                          a,
                                          style: const TextStyle(fontSize: 20),
                                        ),
                                        selected: _avatar == a,
                                        onSelected:
                                            (_) => setState(() => _avatar = a),
                                      ),
                                    )
                                    .toList(),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'JAMB exam date',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Used for the countdown on your home screen.',
                            style: TextStyle(fontSize: 12),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(Icons.event),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _examDate == null
                                      ? 'Not set'
                                      : _formatDate(_examDate!),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _pickExamDate,
                                icon: const Icon(Icons.edit_calendar),
                                label: Text(
                                  _examDate == null ? 'Set date' : 'Change',
                                ),
                              ),
                              if (_examDate != null)
                                IconButton(
                                  tooltip: 'Clear date',
                                  icon: const Icon(Icons.clear),
                                  onPressed: _clearExamDate,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Study reminder',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'A reminder shows inside the app when it is '
                            'time to study and you have not yet studied '
                            'today.',
                            style: TextStyle(fontSize: 12),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Daily reminder'),
                            value: _reminderEnabled,
                            onChanged:
                                (v) => setState(() => _reminderEnabled = v),
                          ),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            enabled: _reminderEnabled,
                            leading: const Icon(Icons.schedule),
                            title: const Text('Remind me at'),
                            trailing: Text(
                              _reminderTime.format(context),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            onTap: _reminderEnabled ? _pickTime : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Appearance',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          SegmentedButton<ThemeMode>(
                            segments: const [
                              ButtonSegment(
                                value: ThemeMode.system,
                                label: Text('System'),
                              ),
                              ButtonSegment(
                                value: ThemeMode.light,
                                label: Text('Light'),
                              ),
                              ButtonSegment(
                                value: ThemeMode.dark,
                                label: Text('Dark'),
                              ),
                            ],
                            selected: {ThemeService.notifier.value},
                            onSelectionChanged: (modes) {
                              ThemeService.setMode(modes.first);
                              setState(() {});
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Profiles',
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _addProfile,
                                icon: const Icon(Icons.person_add),
                                label: const Text('Add profile'),
                              ),
                            ],
                          ),
                          const Text(
                            'For siblings sharing one phone: each '
                            'profile keeps its own progress.',
                            style: TextStyle(fontSize: 12),
                          ),
                          for (final p in _profiles)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Text(
                                p.avatar,
                                style: const TextStyle(fontSize: 28),
                              ),
                              title: Text(p.name.isEmpty ? 'Student' : p.name),
                              trailing:
                                  p.id == (_activeProfile?.id ?? '')
                                      ? const Icon(
                                        Icons.check_circle,
                                        color: Colors.green,
                                      )
                                      : IconButton(
                                        tooltip: 'Delete profile',
                                        icon: const Icon(Icons.delete_outline),
                                        onPressed: () => _confirmDelete(p),
                                      ),
                              onTap:
                                  p.id == (_activeProfile?.id ?? '')
                                      ? null
                                      : () => _switchTo(p),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.save),
                    label: const Text('Save profile'),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
    );
  }

  Widget _levelCard(ColorScheme cs) {
    final p = _progress!;
    final level = GamificationService.levelForXp(p.xp);
    final into = GamificationService.xpIntoLevel(p.xp);
    final needed = GamificationService.xpForNextLevel(p.xp);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(p.avatar, style: const TextStyle(fontSize: 36)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${p.name.isEmpty ? 'Student' : p.name} • Level $level',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${GamificationService.titleForLevel(level)} • ${p.xp} XP',
                        style: TextStyle(color: cs.primary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: needed == 0 ? 1 : into / needed,
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
              backgroundColor: cs.surfaceContainerHighest,
            ),
            const SizedBox(height: 4),
            Text(
              '$into / $needed XP to level ${level + 1}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

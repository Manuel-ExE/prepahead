import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/study_repository.dart';
import '../models/onboarding.dart';
import '../models/student_progress.dart';
import '../models/study_models.dart';
import '../widgets/playful_ui.dart';
import 'onboarding_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.repository,
  });

  final StudyRepository repository;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late Future<StudentProfile> _profile;
  late Future<OnboardingPreferences?> _onboarding;
  final _nameController = TextEditingController();
  final _schoolController = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _schoolController.dispose();
    super.dispose();
  }

  void _reload() {
    _profile = widget.repository.loadStudentProfile();
    _onboarding = widget.repository.loadOnboardingPreferences();
    _profile.then((profile) {
      if (!mounted) return;
      _nameController.text = profile.name ?? '';
      _schoolController.text = profile.school ?? '';
    });
  }

  Future<void> _saveProfile() async {
    setState(() => _saving = true);
    try {
      await widget.repository.saveStudentProfile(
        StudentProfile(
          name: _nameController.text,
          school: _schoolController.text,
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Profile saved.')));
      }
    } catch (error) {
      _showError('Could not save your profile: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editLearningPath(OnboardingPreferences? current) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder:
            (_) => OnboardingScreen(
              initial: current,
              onComplete: (prefs) async {
                await widget.repository.saveOnboardingPreferences(prefs);
                if (mounted) {
                  setState(_reload);
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Learning path updated.')),
                  );
                }
              },
            ),
      ),
    );
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: PlayfulBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            const AnimatedEntrance(
              child: Text(
                'Your profile',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'These details are stored only on this device.',
              style: TextStyle(color: AppPalette.mutedInk),
            ),
            const SizedBox(height: 18),
            GlassPanel(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Your name',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _schoolController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'School or preferred school',
                      prefixIcon: Icon(Icons.school_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _saving ? null : _saveProfile,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(_saving ? 'Saving…' : 'Save profile'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            const Text(
              'Learning path',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Your department, intended course and JAMB subjects. Change these anytime.',
              style: TextStyle(color: AppPalette.mutedInk),
            ),
            const SizedBox(height: 12),
            FutureBuilder<OnboardingPreferences?>(
              future: _onboarding,
              builder: (context, snapshot) {
                final prefs = snapshot.data;
                return GlassPanel(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (prefs == null) ...[
                        const Text(
                          'No learning path saved yet.',
                          style: TextStyle(color: AppPalette.mutedInk),
                        ),
                      ] else ...[
                        Text(
                          prefs.course,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          prefs.department,
                          style: const TextStyle(color: AppPalette.mutedInk),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          prefs.subjectIds.map(displaySubjectName).join(', '),
                          style: const TextStyle(height: 1.35),
                        ),
                        if (prefs.examYear > 0) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Exam year ${prefs.examYear}',
                            style: const TextStyle(
                              color: AppPalette.mutedInk,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ],
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () => _editLearningPath(prefs),
                        icon: const Icon(Icons.route_rounded),
                        label: Text(
                          prefs == null
                              ? 'Set learning path'
                              : 'Change learning path',
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

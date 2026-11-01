import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_palette.dart';
import '../data/study_repository.dart';
import '../models/student_progress.dart';

class StudentGoalsScreen extends StatefulWidget {
  const StudentGoalsScreen({super.key, required this.repository});

  final StudyRepository repository;

  @override
  State<StudentGoalsScreen> createState() => _StudentGoalsScreenState();
}

class _StudentGoalsScreenState extends State<StudentGoalsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _scoreController = TextEditingController();
  final _schoolController = TextEditingController();
  late Future<StudentGoals> _goalsFuture;
  DateTime? _examDate;
  bool _initialized = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _goalsFuture = widget.repository.loadStudentGoals();
  }

  @override
  void dispose() {
    _scoreController.dispose();
    _schoolController.dispose();
    super.dispose();
  }

  void _initialize(StudentGoals goals) {
    if (_initialized) return;
    _initialized = true;
    _examDate = goals.examDate;
    _scoreController.text = goals.targetScore?.toString() ?? '';
    _schoolController.text = goals.schoolChoice ?? '';
  }

  Future<void> _pickExamDate() async {
    final today = DateTime.now();
    final now = DateTime(today.year, today.month, today.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _examDate != null && !_examDate!.isBefore(now)
          ? _examDate!
          : now.add(const Duration(days: 90)),
      firstDate: now,
      lastDate: DateTime(now.year + 3, now.month, now.day),
      helpText: 'Choose your JAMB exam date',
    );
    if (picked != null) setState(() => _examDate = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final score = int.tryParse(_scoreController.text.trim());
      await widget.repository.saveStudentGoals(
        StudentGoals(
          examDate: _examDate,
          targetScore: score,
          schoolChoice: _schoolController.text.trim().isEmpty
              ? null
              : _schoolController.text.trim(),
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save your goals: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _dateLabel(DateTime? date) {
    if (date == null) return 'Choose your exam date';
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My JAMB goals')),
        body: SafeArea(
          child: FutureBuilder<StudentGoals>(
            future: _goalsFuture,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Text('Could not load your goals. ${snapshot.error}'),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              _initialize(snapshot.data!);
              return Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppPalette.orangeTint,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.flag_rounded,
                              color: AppPalette.orangeInk, size: 28),
                          SizedBox(height: 12),
                          Text(
                            'Your destination. Your pace.',
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              color: AppPalette.ink,
                            ),
                          ),
                          SizedBox(height: 6),
                          Text(
                            'Set a personal target. We’ll keep your plan visible on this device.',
                            style: TextStyle(height: 1.4),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text('EXAM DATE',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                            color: AppPalette.mutedInk)),
                    const SizedBox(height: 8),
                    Card(
                      child: ListTile(
                        onTap: _pickExamDate,
                        leading: const CircleAvatar(
                          backgroundColor: AppPalette.orangeTint,
                          child: Icon(Icons.calendar_month_rounded,
                              color: AppPalette.orangeInk),
                        ),
                        title: Text(_dateLabel(_examDate)),
                        subtitle: Text(_examDate == null
                            ? 'Add your date to start the countdown'
                            : 'You can update this whenever your schedule changes'),
                        trailing: const Icon(Icons.edit_calendar_rounded),
                      ),
                    ),
                    if (_examDate != null)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => setState(() => _examDate = null),
                          icon: const Icon(Icons.close_rounded, size: 16),
                          label: const Text('Remove date'),
                        ),
                      ),
                    const SizedBox(height: 14),
                    const Text('TARGET SCORE',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                            color: AppPalette.mutedInk)),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _scoreController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(3),
                      ],
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.bolt_rounded),
                        labelText: 'Your preferred JAMB score',
                        hintText: 'e.g. 280',
                        helperText: 'JAMB UTME score range: 0–400',
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) return null;
                        final score = int.tryParse(value.trim());
                        if (score == null || score < 0 || score > 400) {
                          return 'Enter a score from 0 to 400';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 18),
                    const Text('SCHOOL OF CHOICE',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                            color: AppPalette.mutedInk)),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _schoolController,
                      textCapitalization: TextCapitalization.words,
                      maxLength: 80,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.school_rounded),
                        labelText: 'University, polytechnic or college',
                        hintText: 'e.g. University of Lagos',
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check_rounded),
                      label: Text(_saving ? 'Saving…' : 'Save my goals'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppPalette.orangeInk,
                        minimumSize: const Size.fromHeight(54),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Goals are personal planning aids, not a guarantee of admission or a predicted official score.',
                      textAlign: TextAlign.center,
                      style:
                          TextStyle(fontSize: 12, color: AppPalette.mutedInk),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
}

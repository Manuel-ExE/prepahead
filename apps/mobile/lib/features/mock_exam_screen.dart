import 'dart:async';

import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/study_repository.dart';
import '../models/history_models.dart';
import '../models/study_models.dart';
import 'session_review_screen.dart';

class MockExamScreen extends StatefulWidget {
  const MockExamScreen({
    super.key,
    required this.repository,
    required this.config,
  });

  final StudyRepository repository;
  final MockExamConfig config;

  @override
  State<MockExamScreen> createState() => _MockExamScreenState();
}

class _MockExamScreenState extends State<MockExamScreen> {
  late Future<MockExamSession> _future;
  late final Timer _ticker;
  DateTime? _startedAt;

  @override
  void initState() {
    super.initState();
    _future = widget.repository.startMockExam(widget.config);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  Duration get _elapsed {
    final start = _startedAt;
    if (start == null) return Duration.zero;
    final diff = DateTime.now().difference(start);
    return diff.isNegative ? Duration.zero : diff;
  }

  Future<void> _submit(MockExamSession session) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (_) => AlertDialog(
            title: const Text('Submit exam?'),
            content: const Text(
              'You can review every answer with explanations after submitting.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Keep practising'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Submit'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    final result = await widget.repository.completeMockExam(session.id);
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder:
            (_) => SessionReviewScreen(
              repository: widget.repository,
              result: result,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.config.title)),
    body: SafeArea(
      child: FutureBuilder<MockExamSession>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Could not start exam: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final session = snapshot.data!;
          _startedAt ??= session.startedAt;
          return LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 360;
              return Column(
                children: [
                  _TimerBar(
                    config: widget.config,
                    elapsed: _elapsed,
                    answered: session.answers.length,
                    total: session.questionIds.length,
                    compact: compact,
                  ),
                  Expanded(
                    child: _QuestionPager(
                      repository: widget.repository,
                      session: session,
                      compact: compact,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      8,
                      16,
                      compact ? 8 : 14,
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => _submit(session),
                        icon: const Icon(Icons.done_all_rounded),
                        label: const Text('Submit exam'),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    ),
  );
}

class _TimerBar extends StatelessWidget {
  const _TimerBar({
    required this.config,
    required this.elapsed,
    required this.answered,
    required this.total,
    required this.compact,
  });

  final MockExamConfig config;
  final Duration elapsed;
  final int answered;
  final int total;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final remaining = config.duration - elapsed;
    final overtime = remaining.isNegative;
    final shown = overtime ? Duration.zero : remaining;
    final mm = shown.inMinutes.remainder(60).toString().padLeft(2, '0');
    final ss = shown.inSeconds.remainder(60).toString().padLeft(2, '0');
    return Container(
      width: double.infinity,
      color: overtime ? AppPalette.orangeTint : AppPalette.blueTint,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 16,
        vertical: compact ? 6 : 10,
      ),
      child: Row(
        children: [
          Icon(
            Icons.timer_outlined,
            size: compact ? 16 : 20,
            color: overtime ? AppPalette.orangeInk : AppPalette.oliveInk,
          ),
          const SizedBox(width: 6),
          Text(
            overtime ? '+$mm:$ss overtime' : '$mm:$ss left',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: compact ? 12 : 14,
              color: overtime ? AppPalette.orangeInk : AppPalette.oliveInk,
            ),
          ),
          const Spacer(),
          Text(
            '$answered/$total answered',
            style: TextStyle(
              fontSize: compact ? 11 : 13,
              color: AppPalette.mutedInk,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuestionPager extends StatefulWidget {
  const _QuestionPager({
    required this.repository,
    required this.session,
    required this.compact,
  });

  final StudyRepository repository;
  final MockExamSession session;
  final bool compact;

  @override
  State<_QuestionPager> createState() => _QuestionPagerState();
}

class _QuestionPagerState extends State<_QuestionPager> {
  final PageController _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _answer(String questionId, int optionIndex) async {
    await widget.repository.answerMockQuestion(
      sessionId: widget.session.id,
      questionId: questionId,
      selectedIndex: optionIndex,
    );
    if (!mounted) return;
    setState(() {});
    if (_index < widget.session.questionIds.length - 1) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ids = widget.session.questionIds;
    return PageView.builder(
      controller: _controller,
      onPageChanged: (i) => setState(() => _index = i),
      itemCount: ids.length,
      itemBuilder: (context, index) {
        final id = ids[index];
        final question = widget.repository.questionById(id);
        if (question == null) {
          return const Center(child: Text('Question missing'));
        }
        final selected = widget.session.answers[id];
        return ListView(
          padding: EdgeInsets.fromLTRB(
            widget.compact ? 10 : 16,
            widget.compact ? 8 : 12,
            widget.compact ? 10 : 16,
            8,
          ),
          children: [
            Text(
              'Question ${index + 1} of ${ids.length} · ${displaySubjectName(question.subjectId)}',
              style: TextStyle(
                fontSize: widget.compact ? 11 : 12,
                color: AppPalette.mutedInk,
              ),
            ),
            SizedBox(height: widget.compact ? 6 : 10),
            Text(
              question.prompt,
              style: TextStyle(
                fontSize: widget.compact ? 15 : 17,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
            SizedBox(height: widget.compact ? 10 : 16),
            for (var i = 0; i < question.options.length; i++)
              _OptionTile(
                label: question.options[i],
                index: i,
                selected: selected == i,
                compact: widget.compact,
                onTap: () => _answer(id, i),
              ),
          ],
        );
      },
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.label,
    required this.index,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  final String label;
  final int index;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final letter = String.fromCharCode(65 + index);
    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 6 : 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 14,
            vertical: compact ? 9 : 12,
          ),
          decoration: BoxDecoration(
            color:
                selected ? AppPalette.blueTint : Colors.white,
            border: Border.all(
              color: selected ? AppPalette.oliveInk : const Color(0xFFD8D2C4),
              width: selected ? 2 : 1,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: compact ? 13 : 15,
                backgroundColor:
                    selected ? AppPalette.oliveInk : AppPalette.sand,
                child: Text(
                  letter,
                  style: TextStyle(
                    fontSize: compact ? 11 : 13,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : AppPalette.ink,
                  ),
                ),
              ),
              SizedBox(width: compact ? 8 : 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(fontSize: compact ? 13 : 15, height: 1.3),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

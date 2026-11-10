import 'package:flutter/material.dart';

import '../models/attempt.dart';
import '../services/storage_service.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<SavedAttempt> _attempts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final attempts = await StorageService.loadAttempts();
    if (!mounted) return;
    setState(() {
      _attempts = attempts;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('All attempts'),
        actions: [
          if (_attempts.isNotEmpty)
            IconButton(
              tooltip: 'Clear history',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () => _confirmClear(),
            ),
        ],
      ),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : _attempts.isEmpty
              ? const Center(child: Text('No attempts yet.'))
              : ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: _attempts.length,
                itemBuilder: (context, i) {
                  final a = _attempts[i];
                  final color = a.scorePct >= 50 ? Colors.green : Colors.red;
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: color.withOpacity(0.15),
                        child: Text(
                          '${a.scorePct.round()}',
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      title: Text('${a.correct}/${a.total} correct'),
                      subtitle: Text(
                        a.weakTopics.isEmpty
                            ? _formatDate(a.date)
                            : '${_formatDate(a.date)}\nWeak: ${a.weakTopics.join(', ')}',
                      ),
                      isThreeLine: a.weakTopics.isNotEmpty,
                    ),
                  );
                },
              ),
    );
  }

  Future<void> _confirmClear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Clear history?'),
            content: const Text(
              'All saved attempts will be deleted permanently.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Clear'),
              ),
            ],
          ),
    );
    if (ok == true) {
      await StorageService.clearHistory();
      _load();
    }
  }

  String _formatDate(DateTime d) =>
      '${d.day}/${d.month}/${d.year} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

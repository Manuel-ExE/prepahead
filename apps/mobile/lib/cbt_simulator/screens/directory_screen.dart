import 'package:flutter/material.dart';

import '../services/directory_service.dart';

/// Complete Nigerian university and polytechnic directory with
/// admission information. Fully offline.
class DirectoryScreen extends StatelessWidget {
  const DirectoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Institutions'),
          bottom: const TabBar(
            tabs: [Tab(text: 'Universities'), Tab(text: 'Polytechnics')],
          ),
        ),
        body: const TabBarView(
          children: [
            _DirectoryList(
              kind: _Kind.universities,
              load: DirectoryService.loadUniversities,
            ),
            _DirectoryList(
              kind: _Kind.polytechnics,
              load: DirectoryService.loadPolytechnics,
            ),
          ],
        ),
      ),
    );
  }
}

enum _Kind { universities, polytechnics }

class _DirectoryList extends StatefulWidget {
  final _Kind kind;
  final Future<List<Institution>> Function() load;

  const _DirectoryList({required this.kind, required this.load});

  @override
  State<_DirectoryList> createState() => _DirectoryListState();
}

class _DirectoryListState extends State<_DirectoryList> {
  String _query = '';
  String _type = 'All';
  late Future<List<Institution>> _future;

  static const List<String> _types = ['All', 'Federal', 'State', 'Private'];

  @override
  void initState() {
    super.initState();
    _future = widget.load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final plural =
        widget.kind == _Kind.universities ? 'universities' : 'polytechnics';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'Search by name, state or city',
              prefixIcon: const Icon(Icons.search),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _query = v.toLowerCase()),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children:
                _types
                    .map(
                      (t) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(t),
                          selected: _type == t,
                          onSelected: (_) => setState(() => _type = t),
                        ),
                      ),
                    )
                    .toList(),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Institution>>(
            future: _future,
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final all =
                  snap.data!
                      .where((i) => _type == 'All' || i.type == _type)
                      .where(
                        (i) =>
                            _query.isEmpty ||
                            i.name.toLowerCase().contains(_query) ||
                            i.state.toLowerCase().contains(_query) ||
                            i.city.toLowerCase().contains(_query),
                      )
                      .toList();
              return ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  Text(
                    '${all.length} $plural',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  ...all.map(
                    (i) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text(
                          i.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${i.type} • ${i.city}${i.city.isEmpty ? '' : ', '}${i.state}',
                        ),
                        trailing: Text(
                          i.acronym,
                          style: TextStyle(fontSize: 12, color: cs.primary),
                        ),
                        onTap: () => _showDetail(context, i),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  void _showDetail(BuildContext context, Institution i) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder:
          (ctx) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              children: [
                Text(
                  i.name,
                  style: Theme.of(
                    ctx,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                if (i.acronym.isNotEmpty)
                  Text(
                    i.acronym,
                    style: TextStyle(
                      color: Theme.of(ctx).colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                const Divider(height: 24),
                _row('Type', i.type),
                _row('Category', i.category),
                _row('State', i.state),
                _row('City / campus', i.city),
                _row('Founded', i.founded?.toString() ?? 'Unknown'),
                const Divider(height: 24),
                Text(
                  'Admission route',
                  style: Theme.of(
                    ctx,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Admission is through JAMB: sit the UTME and choose this '
                  'institution as first choice. Candidates need five O-Level '
                  'credit passes in relevant subjects (including English and, '
                  'for universities, usually Mathematics) in not more than two '
                  'sittings. Universities also run post-UTME screening, and '
                  'each sets its own departmental cut-off marks each year. '
                  'Polytechnics admit for ND (and HND) programmes, also via '
                  'the UTME and their own screening. Always confirm current '
                  'requirements on the institution or JAMB website, as they '
                  'change from year to year.',
                ),
              ],
            ),
          ),
    );
  }

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );
}

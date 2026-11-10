import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class NigerianInstitution {
  const NigerianInstitution({
    required this.name,
    required this.state,
    required this.category,
    required this.ownership,
    this.acronym,
    this.city,
    this.founded,
  });

  final String name;
  final String state;
  final String category;
  final String ownership;
  final String? acronym;
  final String? city;
  final int? founded;

  factory NigerianInstitution.fromJson(Map<String, dynamic> json) {
    return NigerianInstitution(
      name: json['name'] as String,
      state: json['state'] as String,
      category: json['category'] as String,
      ownership: json['ownership'] as String,
      acronym: json['acronym'] as String?,
      city: json['city'] as String?,
      founded: (json['founded'] as num?)?.toInt(),
    );
  }
}

class InstitutionPickerSheet extends StatefulWidget {
  const InstitutionPickerSheet({super.key, this.selectedName});

  final String? selectedName;

  static Future<NigerianInstitution?> show(
    BuildContext context, {
    String? selectedName,
  }) {
    return showModalBottomSheet<NigerianInstitution>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => InstitutionPickerSheet(selectedName: selectedName),
    );
  }

  @override
  State<InstitutionPickerSheet> createState() => _InstitutionPickerSheetState();
}

class _InstitutionPickerSheetState extends State<InstitutionPickerSheet> {
  final _searchController = TextEditingController();
  List<NigerianInstitution> _all = [];
  List<NigerianInstitution> _filtered = [];
  String _activeFilter = 'All';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final raw = await rootBundle.loadString(
        'assets/institutions_dataset.json',
      );
      final list =
          (json.decode(raw) as List)
              .map(
                (e) => NigerianInstitution.fromJson(e as Map<String, dynamic>),
              )
              .toList();
      setState(() {
        _all = list;
        _filtered = list;
        _isLoading = false;
      });
    } catch (_) {
      setState(() => _isLoading = false);
    }
  }

  void _onSearchChanged() {
    final query = _searchController.text.trim().toLowerCase();
    setState(() {
      _filtered =
          _all.where((inst) {
            final matchesQuery =
                inst.name.toLowerCase().contains(query) ||
                inst.state.toLowerCase().contains(query);
            if (_activeFilter == 'Universities') {
              return matchesQuery && inst.category == 'University';
            }
            if (_activeFilter == 'Polytechnics') {
              return matchesQuery && inst.category == 'Polytechnic';
            }
            return matchesQuery;
          }).toList();
    });
  }

  void _setFilter(String filter) {
    setState(() {
      _activeFilter = filter;
      _onSearchChanged();
    });
  }

  void _showInstitutionDetails(NigerianInstitution institution) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final location = [
          if (institution.city != null && institution.city!.isNotEmpty)
            institution.city,
          if (institution.state.isNotEmpty) '${institution.state} State',
        ].whereType<String>().join(' • ');
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  institution.name,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                if (location.isNotEmpty) Text('Location: $location'),
                Text('Type: ${institution.ownership} ${institution.category}'),
                if (institution.acronym != null &&
                    institution.acronym!.isNotEmpty)
                  Text('Acronym: ${institution.acronym}'),
                if (institution.founded != null)
                  Text('Founded: ${institution.founded}'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFFF7F5F0),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.black26,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Select school of choice',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF335C4A),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search by institution name or state…',
                        prefixIcon: const Icon(
                          Icons.search,
                          color: Color(0xFF335C4A),
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children:
                          ['All', 'Universities', 'Polytechnics'].map((filter) {
                            final isSelected = _activeFilter == filter;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: FilterChip(
                                label: Text(filter),
                                selected: isSelected,
                                onSelected: (_) => _setFilter(filter),
                                selectedColor: const Color(0xFFDEE8E2),
                                checkmarkColor: const Color(0xFF335C4A),
                                labelStyle: TextStyle(
                                  color:
                                      isSelected
                                          ? const Color(0xFF335C4A)
                                          : Colors.black87,
                                  fontWeight:
                                      isSelected
                                          ? FontWeight.w600
                                          : FontWeight.normal,
                                ),
                              ),
                            );
                          }).toList(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child:
                    _isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : _filtered.isEmpty
                        ? const Center(child: Text('No institutions found'))
                        : ListView.separated(
                          controller: scrollController,
                          itemCount: _filtered.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final inst = _filtered[index];
                            final isSelected = inst.name == widget.selectedName;
                            return ListTile(
                              title: Text(
                                inst.name,
                                style: TextStyle(
                                  fontWeight:
                                      isSelected
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                  color:
                                      isSelected
                                          ? const Color(0xFF335C4A)
                                          : Colors.black87,
                                ),
                              ),
                              subtitle: Text(
                                '${inst.state} State • ${inst.ownership} ${inst.category}',
                              ),
                              trailing:
                                  isSelected
                                      ? const Icon(
                                        Icons.check_circle,
                                        color: Color(0xFF335C4A),
                                      )
                                      : null,
                              onTap: () => Navigator.of(context).pop(inst),
                              onLongPress: () => _showInstitutionDetails(inst),
                            );
                          },
                        ),
              ),
            ],
          ),
        );
      },
    );
  }
}

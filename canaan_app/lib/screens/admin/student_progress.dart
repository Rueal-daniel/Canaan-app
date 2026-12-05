import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/language_service.dart';
import '../../services/progress_service.dart';
import '../../widgets/admin_premium.dart';
import '../../widgets/animations.dart';
import '../../widgets/star_rating.dart';
import 'evaluate_student.dart';

/// Admin → Students → Student Progress.
///
/// Section tabs + search + modern student cards (no tables). Each card
/// shows live Attendance / Memory Verse percentages plus the Admin's
/// Participation / Discipline evaluation and overall stars.
class AdminStudentProgressPage extends StatefulWidget {
  final String adminName;
  const AdminStudentProgressPage({super.key, this.adminName = ''});

  @override
  State<AdminStudentProgressPage> createState() =>
      _AdminStudentProgressPageState();
}

class _AdminStudentProgressPageState extends State<AdminStudentProgressPage>
    with SingleTickerProviderStateMixin {
  final _client = Supabase.instance.client;
  late TabController _tabController;
  final _searchController = TextEditingController();

  static const _sections = ['sub-junior', 'junior', 'senior'];

  List<StudentProgressBundle> _items = [];
  String _search = '';
  bool _isLoading = true;
  String? _loadError;
  final List<StreamSubscription> _subs = [];

  String get _section => _sections[_tabController.index];

  String _prettySection(String s) {
    if (s == 'sub-junior') return tr('sec_sub');
    if (s == 'junior') return tr('sec_jun');
    if (s == 'senior') return tr('sec_sen');
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted) _fetch();
    });
    _fetch();
    _watch();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  void _watch() {
    void listen(String table) {
      try {
        _subs.add(_client
            .from(table)
            .stream(primaryKey: ['id'])
            .listen((_) {
              if (mounted) _fetch(silent: true);
            }));
      } catch (_) {}
    }

    listen('students');
    listen('attendance_reports');
    listen(ProgressService.evalTable);
    listen('recitation_sub_junior');
    listen('recitation_junior');
    listen('recitation_senior');
  }

  Future<void> _fetch({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }
    try {
      final items = await ProgressService.forSection(_section);
      if (mounted) {
        setState(() {
          _items = items;
          _isLoading = false;
          _loadError = null;
        });
      }
    } catch (e) {
      if (mounted && !silent) {
        setState(() {
          _isLoading = false;
          _loadError = 'Could not load progress. ($e)';
        });
      }
    }
  }

  List<StudentProgressBundle> get _visible {
    final q = _search.trim().toLowerCase();
    if (q.isEmpty) return _items;
    return _items
        .where((b) => b.fullName.toLowerCase().contains(q))
        .toList();
  }

  Future<void> _openEvaluate(StudentProgressBundle b) async {
    final saved = await Navigator.push(
      context,
      SlidePageRoute(
        page: EvaluateStudentPage(
          studentId: b.studentId,
          fullName: b.fullName,
          section: b.section,
          adminName: widget.adminName,
        ),
      ),
    );
    if (saved == true && mounted) _fetch(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    return LangBuilder(
      builder: (_) => Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar(
        tr('nav_progress'),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle:
              GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13),
          tabs: [
            Tab(text: tr('sec_sub')),
            Tab(text: tr('sec_jun')),
            Tab(text: tr('sec_sen')),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: AdminSearchBar(
              controller: _searchController,
              hint: '${tr('c_search_student')} 🔍',
              onChanged: (v) => setState(() => _search = v),
              onClear: _search.isNotEmpty
                  ? () {
                      _searchController.clear();
                      setState(() => _search = '');
                    }
                  : null,
            ),
          ),
          Expanded(
            child: _isLoading
                ? const AdminLoading()
                : _loadError != null
                    ? SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(20),
                        child: AdminErrorState(
                          message: _loadError ?? '',
                          onRetry: () => _fetch(),
                        ),
                      )
                    : RefreshIndicator(
                        color: Canaan.royal,
                        onRefresh: () => _fetch(),
                        child: _visible.isEmpty
                            ? ListView(
                                physics:
                                    const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.all(20),
                                children: [
                                  AdminEmpty(
                                    icon: Icons.group_off_rounded,
                                    title: _search.trim().isEmpty
                                        ? trp('pg_no_students',
                                            {'s': _prettySection(_section)})
                                        : trp('pg_no_match',
                                            {'q': _search.trim()}),
                                  ),
                                ],
                              )
                            : ListView.builder(
                                physics:
                                    const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(
                                    20, 8, 20, 24),
                                itemCount: _visible.length,
                                itemBuilder: (_, i) =>
                                    _studentCard(_visible[i]),
                              ),
                      ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _studentCard(StudentProgressBundle b) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AdminCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                PersonAvatar(
                  name: b.fullName,
                  color: Canaan.royal,
                  radius: 23,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.fullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Canaan.semi(15.5)),
                      const SizedBox(height: 2),
                      Text(_prettySection(b.section),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Canaan.meta(12.5)),
                    ],
                  ),
                ),
                StarRating(stars: b.stars, size: 17),
              ],
            ),
            const SizedBox(height: 14),
            _miniRow(tr('pg_attendance'),
                ProgressService.pctLabel(b.attendance.percent),
                Canaan.teal),
            const SizedBox(height: 8),
            _miniRow(tr('nav_memory_verse'),
                ProgressService.pctLabel(b.memory.percent),
                Canaan.violet),
            const SizedBox(height: 8),
            _miniRow(tr('pg_participation'),
                b.evaluation == null
                    ? '—'
                    : '${b.participation}%',
                Canaan.warning),
            const SizedBox(height: 8),
            _miniRow(tr('pg_discipline'),
                b.evaluation == null ? '—' : '${b.discipline}%',
                Canaan.teal),
            const SizedBox(height: 8),
            _miniRow(tr('pg_overall_rating'),
                b.stars == 0
                    ? tr('pg_not_rated')
                    : '${b.stars}.0 / 5 · ${ProgressService.starLabel(b.stars)}',
                Canaan.warning),
            const SizedBox(height: 14),
            AdminPrimaryButton(
              label: tr('pg_evaluate'),
              icon: Icons.rate_review_rounded,
              onPressed: () => _openEvaluate(b),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniRow(String label, String value, Color color) {
    return Row(
      children: [
        SizedBox(
          width: 110,
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Canaan.body)),
        ),
        Expanded(
          child: Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: color)),
        ),
      ],
    );
  }
}

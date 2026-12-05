import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/student_id_service.dart';
import '../../widgets/admin_premium.dart';
import '../../widgets/animations.dart';
import '../id_card_detail.dart';

/// Student ID Cards browser.
///
/// Admin (no [lockedSection]): section tabs + search + grid of every
/// student, with Generate support on the detail page.
/// Teacher ([lockedSection] set): the assigned section only, read-only —
/// no ID generation, no profile edits from here.
class StudentIdCardsPage extends StatefulWidget {
  final String? lockedSection;
  const StudentIdCardsPage({super.key, this.lockedSection});

  @override
  State<StudentIdCardsPage> createState() => _StudentIdCardsPageState();
}

class _StudentIdCardsPageState extends State<StudentIdCardsPage>
    with SingleTickerProviderStateMixin {
  final _client = Supabase.instance.client;
  late TabController _tabController;
  final _searchController = TextEditingController();

  static const _sections = ['sub-junior', 'junior', 'senior'];

  bool get _locked =>
      widget.lockedSection != null && widget.lockedSection!.isNotEmpty;
  // Teachers never manage IDs; only the all-sections Admin view does.
  bool get _canManage => !_locked;

  List<Map<String, dynamic>> _students = [];
  String _search = '';
  bool _isLoading = true;
  String? _loadError;
  StreamSubscription? _sub;

  String get _section => _locked
      ? StudentIdService.normalizeSection(widget.lockedSection)
      : _sections[_tabController.index];

  String _prettySection(String s) {
    if (s == 'sub-junior') return 'Sub Junior';
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (!_locked && mounted) _fetch();
    });
    _fetch();
    try {
      _sub = _client
          .from('students')
          .stream(primaryKey: ['id']).listen((_) {
        if (mounted) _fetch(silent: true);
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _fetch({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }
    try {
      // select('*') keeps photo/ID working with or without the
      // student_id_number migration.
      final rows = await _client
          .from('students')
          .select('*')
          .eq('section', _section)
          .order('full_name');
      if (mounted) {
        setState(() {
          _students = List<Map<String, dynamic>>.from(rows);
          _isLoading = false;
          _loadError = null;
        });
      }
    } catch (e) {
      if (mounted && !silent) {
        setState(() {
          _isLoading = false;
          _loadError = 'Could not load students. ($e)';
        });
      }
    }
  }

  List<Map<String, dynamic>> get _visible {
    final q = _search.trim().toLowerCase();
    if (q.isEmpty) return _students;
    return _students.where((s) {
      final name = ((s['full_name'] ?? '').toString()).toLowerCase();
      final id =
          StudentIdService.idNumberOf(s).toLowerCase();
      return name.contains(q) || id.contains(q);
    }).toList();
  }

  void _openCard(Map<String, dynamic> s) {
    Navigator.push(
      context,
      SlidePageRoute(
        page: IdCardDetailPage(
          studentId: (s['id'] ?? '').toString(),
          canManage: _canManage,
        ),
      ),
    ).then((_) {
      if (mounted) _fetch(silent: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar(
        'Student ID Cards',
        bottom: _locked
            ? null
            : TabBar(
                controller: _tabController,
                indicatorColor: Colors.white,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                labelStyle: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600, fontSize: 13),
                tabs: const [
                  Tab(text: 'Sub Junior'),
                  Tab(text: 'Junior'),
                  Tab(text: 'Senior'),
                ],
              ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_locked)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: AdminCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(Icons.group_rounded,
                        color: Canaan.violet, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('My Section: ${_prettySection(_section)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Canaan.semi(14)),
                    ),
                  ],
                ),
              ),
            )
          else
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: AdminHeader(
                icon: Icons.badge_rounded,
                title: 'Student ID Cards',
                subtitle: 'Browse students and view their ID cards.',
                accent: Canaan.royal,
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: AdminSearchBar(
              controller: _searchController,
              hint: 'Search Student 🔍',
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
                                    icon: Icons.badge_outlined,
                                    title: _search.trim().isEmpty
                                        ? 'No students in ${_prettySection(_section)} yet.'
                                        : 'No students match "$_search".',
                                  ),
                                ],
                              )
                            : GridView.builder(
                                physics:
                                    const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(
                                    20, 8, 20, 24),
                                gridDelegate:
                                    const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 260,
                                  mainAxisSpacing: 12,
                                  crossAxisSpacing: 12,
                                  mainAxisExtent: 262,
                                ),
                                itemCount: _visible.length,
                                itemBuilder: (_, i) =>
                                    _miniCard(_visible[i]),
                              ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _miniCard(Map<String, dynamic> s) {
    final name = ((s['full_name'] ?? '').toString().trim().isEmpty)
        ? 'Student'
        : (s['full_name'] ?? '').toString().trim();
    final photo =
        StudentIdService.photoUrl(s['photo_url']?.toString());
    final idNumber = StudentIdService.idNumberOf(s);
    return AdminCard(
      padding: const EdgeInsets.all(16),
      onTap: () => _openCard(s),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          PersonAvatar(
            name: name,
            photoUrl: photo,
            radius: 30,
            color: Canaan.royal,
          ),
          const SizedBox(height: 10),
          Text(name,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Canaan.semi(14.5)),
          const SizedBox(height: 2),
          Text(_prettySection((s['section'] ?? '').toString()),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Canaan.meta(12)),
          const SizedBox(height: 8),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: idNumber.isEmpty
                  ? Canaan.border
                  : Canaan.navy,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(idNumber.isEmpty ? 'PENDING' : idNumber,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                    color: idNumber.isEmpty
                        ? Canaan.muted
                        : Colors.white)),
          ),
          const SizedBox(height: 10),
          AdminOutlineButton(
            label: 'View ID Card',
            onPressed: () => _openCard(s),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/leave_service.dart';
import '../../services/notification_service.dart';
import '../../widgets/admin_premium.dart';

/// Admin → Teachers → Teacher Attendance.
///
/// Admin marks teacher attendance per section. Exactly two statuses:
/// Present / Absent — no Late anywhere. One record per teacher + date
/// (re-submit updates instead of duplicating).
class TeacherAttendanceAdmin extends StatefulWidget {
  const TeacherAttendanceAdmin({super.key});

  @override
  State<TeacherAttendanceAdmin> createState() =>
      _TeacherAttendanceAdminState();
}

class _TeacherAttendanceAdminState extends State<TeacherAttendanceAdmin>
    with SingleTickerProviderStateMixin {
  final _client = Supabase.instance.client;
  late TabController _tabController;
  final _searchController = TextEditingController();

  static const _sections = ['sub-junior', 'junior', 'senior'];

  List<Map<String, dynamic>> _teachers = [];
  // teacher id -> present|absent for today's date
  Map<String, String> _statuses = {};
  String _searchQuery = '';
  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _loadFailed = false;
  int _lastTabIndex = 0;
  // One-time rule: once today's attendance is submitted, it locks.
  bool _alreadySubmitted = false;

  // Saturday-only marking (teachers' Sunday School day).
  // Set to false to temporarily allow marking on any day.
  static const bool _enforceSaturdayOnly = true;

  bool get _isSaturday =>
      !_enforceSaturdayOnly ||
      DateTime.now().weekday == DateTime.saturday;

  String get _currentSection => _sections[_tabController.index];

  String get _todayStr {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  String get _todayLabel {
    final now = DateTime.now();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[now.month - 1]} ${now.day}, ${now.year}';
  }

  /// Total count of ALL loaded teachers (not just the current tab's section).
  int get _total => _teachers.length;
  int get _present =>
      _visible.where((t) => _statuses[t['id'].toString()] == 'present').length;
  int get _absent =>
      _visible.where((t) => _statuses[t['id'].toString()] == 'absent').length;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_onTabChanged);
    _load();
  }

  void _onTabChanged() {
    // TabController fires on every animation tick — only rebuild when
    // the selected tab actually settles, otherwise each swipe triggers
    // dozens of setStates and the page stutters / looks frozen.
    if (_tabController.indexIsChanging) return;
    if (_tabController.index == _lastTabIndex) return;
    _lastTabIndex = _tabController.index;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  String _prettySection(String section) {
    if (section == 'sub-junior') return 'Sub Junior';
    if (section.isEmpty) return section;
    return section[0].toUpperCase() + section.substring(1);
  }

  List<Map<String, dynamic>> get _visible =>
      _visibleFor(_currentSection);

  /// Section comparison is normalized ('Sub Junior', 'sub-junior',
  /// 'SUB-JUNIOR' all match) so the list can never go silently blank
  /// because of a casing/format difference in stored rows.
  List<Map<String, dynamic>> _visibleFor(String section) {
    final q = _searchQuery.toLowerCase();
    final want = LeaveService.normalizeSection(section);
    return _teachers.where((t) {
      final teacherSection = LeaveService.normalizeSection(
          (t['section'] ?? '').toString());
      // Include teachers with no assigned section in every tab so they
      // are never hidden from attendance marking.
      if (teacherSection.isNotEmpty && teacherSection != want) {
        return false;
      }
      if (q.isEmpty) return true;
      final name = (t['full_name'] ?? '').toString().toLowerCase();
      final email = (t['email'] ?? '').toString().toLowerCase();
      return name.contains(q) || email.contains(q);
    }).toList();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final teachers = await _client
          .from('teachers')
          .select('id, full_name, email, section')
          .order('full_name');
      final list = List<Map<String, dynamic>>.from(teachers);

      // Existing records for today (dedupe key: teacher + date).
      // Any record means today was already submitted → lock everything.
      Map<String, String> statuses = {};
      bool alreadySubmitted = false;
      try {
        final existing = await _client
            .from('teacher_attendance')
            .select('teacher_id, status')
            .eq('date', _todayStr);
        final rows = (existing as List);
        alreadySubmitted = rows.isNotEmpty;
        for (final r in rows) {
          final st = (r['status'] ?? '').toString().trim().toLowerCase();
          statuses[r['teacher_id'].toString()] =
              st == 'absent' ? 'absent' : 'present';
        }
      } catch (_) {}

      // Default everyone visible to present.
      for (final t in list) {
        statuses.putIfAbsent(t['id'].toString(), () => 'present');
      }

      if (mounted) {
        setState(() {
          _teachers = list;
          _statuses = statuses;
          _alreadySubmitted = alreadySubmitted;
          _isLoading = false;
          _loadFailed = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadFailed = true;
        });
      }
    }
  }

  void _snack(String message, Color color) {
    adminSnack(context, message, color);
  }

  Future<void> _submit() async {
    if (!_isSaturday) {
      _snack('Attendance can only be done on Saturday.', Canaan.warning);
      return;
    }
    if (_alreadySubmitted) {
      _showAlreadyDonePopup();
      return;
    }
    if (_teachers.isEmpty) return;
    setState(() => _isSubmitting = true);
    try {
      final existingRows = await _client
          .from('teacher_attendance')
          .select('teacher_id')
          .eq('date', _todayStr);
      final existingIds = {
        for (final r in (existingRows as List)) r['teacher_id'].toString()
      };

      // Save every loaded teacher (all sections), not just the open tab.
      for (final t in _teachers) {
        final tid = t['id'].toString();
        final row = <String, dynamic>{
          'teacher_id': tid,
          'teacher_name': (t['full_name'] ?? '').toString(),
          'date': _todayStr,
          'status': _statuses[tid] ?? 'present',
        };
        if (existingIds.contains(tid)) {
          await _client
              .from('teacher_attendance')
              .update(row)
              .eq('teacher_id', tid)
              .eq('date', _todayStr);
        } else {
          await _client.from('teacher_attendance').insert(row);
        }
      }

      if (mounted) {
        setState(() => _alreadySubmitted = true);
      }
      // 🔔 Notify each teacher (fire-and-forget; never blocks submit).
      try {
        for (final t in _teachers) {
          final tid = t['id'].toString();
          NotificationService.teacherAttendanceMarked(
            teacherId: tid,
            status: _statuses[tid] ?? 'present',
            date: _todayStr,
          );
        }
      } catch (_) {}
      _snack('Teacher attendance submitted successfully!', Canaan.teal);
    } catch (e) {
      _snack('Could not submit attendance: $e', Canaan.danger);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showAlreadyDonePopup() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.white,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Canaan.teal,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_rounded,
                  color: Colors.white, size: 36),
            ),
            const SizedBox(height: 16),
            Text('Already Submitted',
                textAlign: TextAlign.center,
                style: Canaan.title(18)),
            const SizedBox(height: 8),
            Text(
              'Today\'s teacher attendance has already been submitted. Thank you!',
              textAlign: TextAlign.center,
              style: Canaan.text(13.5, color: Canaan.muted),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Canaan.teal,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                child: Text('OK',
                    style: GoogleFonts.poppins(
                        fontSize: 15, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar(
        'Teacher Attendance',
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle:
              GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Mark and manage attendance for teachers.',
                    style: Canaan.text(13.5, color: Canaan.muted)),
                const SizedBox(height: 10),
                AdminCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_month_rounded,
                          color: Canaan.royal, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('Attendance Date: $_todayLabel',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Canaan.semi(14)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _summaryRow(),
                if (!_isSaturday || _alreadySubmitted) ...[
                  const SizedBox(height: 12),
                  _lockNotice(),
                ],
                const SizedBox(height: 8),
                AdminSearchBar(
                  controller: _searchController,
                  hint: 'Search teachers',
                  onChanged: (v) => setState(() => _searchQuery = v),
                  onClear: _searchQuery.isNotEmpty
                      ? () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        }
                      : null,
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const AdminLoading()
                : _loadFailed && _teachers.isEmpty
                    ? SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: AdminErrorState(
                          message:
                              'Could not load teachers. Check your connection and try again.',
                          onRetry: _load,
                        ),
                      )
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _teacherListFor(_sections[0]),
                          _teacherListFor(_sections[1]),
                          _teacherListFor(_sections[2]),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _lockNotice() {
    final saturdayLock = !_isSaturday;
    final color = saturdayLock
        ? Canaan.warning
        : Canaan.teal;
    return AdminCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(
              saturdayLock
                  ? Icons.lock_outline_rounded
                  : Icons.check_circle_rounded,
              color: color,
              size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
                saturdayLock
                    ? 'Attendance can only be done on Saturday.'
                    : 'Today\'s attendance is already submitted.',
                style: Canaan.semi(13)),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow() {
    return Row(
      children: [
        Expanded(
            child: StatCard(
                label: 'Total Teachers',
                value: '$_total',
                icon: Icons.groups_rounded,
                color: Canaan.violet)),
        const SizedBox(width: 10),
        Expanded(
            child: StatCard(
                label: 'Present',
                value: '$_present',
                icon: Icons.check_circle_rounded,
                color: Canaan.teal)),
        const SizedBox(width: 10),
        Expanded(
            child: StatCard(
                label: 'Absent',
                value: '$_absent',
                icon: Icons.cancel_rounded,
                color: Canaan.danger)),
      ],
    );
  }

  /// Editing allowed only on Saturday and only before submission.
  bool get _editingAllowed => _isSaturday && !_alreadySubmitted;

  Widget _teacherListFor(String section) {
    final items = _visibleFor(section);
    if (items.isEmpty) {
      return const SingleChildScrollView(
        padding: EdgeInsets.all(20),
        child: AdminEmpty(
          icon: Icons.co_present_rounded,
          title: 'No teachers in this section.',
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      itemCount: items.length + 1,
      itemBuilder: (_, i) {
        if (i == items.length) {
          // Locked: greyed button that explains itself via popup on tap.
          if (!_editingAllowed) {
            return Padding(
              padding: const EdgeInsets.only(top: 8),
              child: AdminPrimaryButton(
                label: _alreadySubmitted
                    ? 'Attendance Submitted'
                    : 'Submit Attendance',
                icon: Icons.lock_outline_rounded,
                color: Canaan.muted,
                onPressed: _showAlreadyDonePopup,
              ),
            );
          }
          return Padding(
            padding: const EdgeInsets.only(top: 8),
            child: AdminPrimaryButton(
              label: 'Submit Attendance',
              icon: Icons.check_rounded,
              loading: _isSubmitting,
              color: Canaan.teal,
              onPressed: _submit,
            ),
          );
        }
        final t = items[i];
        final id = t['id'].toString();
        final name = (t['full_name'] ?? '').toString();
        final current = _statuses[id] ?? 'present';
        final color = current == 'present'
            ? Canaan.teal
            : Canaan.danger;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: PersonTile(
            name: name,
            avatarColor: color,
            meta: [tileMeta((t['email'] ?? '').toString())],
            pills: [
              StatusPill(
                text: _prettySection((t['section'] ?? '').toString()),
                color: Canaan.violet,
              ),
              StatusPill(
                text: current == 'present' ? 'Present' : 'Absent',
                color: color,
              ),
            ],
            trailing: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 110),
              child: AdminCard(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                radius: 10,
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: current,
                    icon: Icon(
                        Icons.arrow_drop_down_rounded,
                        color: _editingAllowed
                            ? color
                            : Canaan.muted),
                    style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: _editingAllowed
                            ? color
                            : Canaan.muted),
                    dropdownColor: Colors.white,
                    items: const [
                      DropdownMenuItem(
                          value: 'present', child: Text('Present')),
                      DropdownMenuItem(
                          value: 'absent', child: Text('Absent')),
                    ],
                    onChanged: _editingAllowed
                        ? (v) {
                            if (v != null) {
                              setState(() => _statuses[id] = v);
                            }
                          }
                        : null,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

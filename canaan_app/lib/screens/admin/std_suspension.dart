import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/auth_service.dart';
import '../../services/session_service.dart';
import '../../widgets/admin_premium.dart';

/// Admin → Students → Student Suspension.
///
/// Suspend / unsuspend student accounts per section.
/// Suspended students cannot log in or keep an active session.
class StdSuspension extends StatefulWidget {
  const StdSuspension({super.key});

  @override
  State<StdSuspension> createState() => _StdSuspensionState();
}

class _StdSuspensionState extends State<StdSuspension>
    with SingleTickerProviderStateMixin {
  final _client = Supabase.instance.client;
  final _authService = AuthService();
  late TabController _tabController;
  final _searchController = TextEditingController();

  static const _sections = ['sub-junior', 'junior', 'senior'];

  List<Map<String, dynamic>> _allStudents = [];
  String _searchQuery = '';
  String _statusFilter = 'all'; // all|active|suspended
  bool _isLoading = true;
  bool _isWorking = false;
  bool _loadFailed = false;
  int _lastTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_onTabChanged);
    _fetchStudents();
  }

  void _onTabChanged() {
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

  Future<void> _fetchStudents() async {
    setState(() => _isLoading = true);
    try {
      final data = await _client
          .from('students')
          .select('id, full_name, username, section, status, photo_url')
          .order('full_name');
      if (mounted) {
        setState(() {
          _allStudents = List<Map<String, dynamic>>.from(data);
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

  String get _currentSection => _sections[_tabController.index];

  String _prettySection(String section) {
    if (section == 'sub-junior') return 'Sub Junior';
    if (section.isEmpty) return section;
    return section[0].toUpperCase() + section.substring(1);
  }

  /// Normalized section match so empty/unset sections appear in every tab.
  List<Map<String, dynamic>> _visibleFor(String section) {
    final q = _searchQuery.toLowerCase();
    final want = section; // raw tab key: sub-junior | junior | senior
    return _allStudents.where((s) {
      final sec = (s['section'] ?? '').toString().trim().toLowerCase();
      // Include students with no assigned section in every tab.
      if (sec.isNotEmpty && sec != want) {
        return false;
      }
      final suspended = AuthService.isSuspended(s);
      if (_statusFilter == 'active' && suspended) return false;
      if (_statusFilter == 'suspended' && !suspended) return false;
      if (q.isEmpty) return true;
      final name = (s['full_name'] ?? '').toString().toLowerCase();
      final username = (s['username'] ?? '').toString().toLowerCase();
      return name.contains(q) || username.contains(q);
    }).toList();
  }

  int _countStatus(String section, {required bool suspended}) {
    return _allStudents.where((s) {
      final sec = (s['section'] ?? '').toString().trim().toLowerCase();
      final inSection = sec.isEmpty || sec == section;
      final isSusp = AuthService.isSuspended(s);
      return inSection && (suspended ? isSusp : !isSusp);
    }).length;
  }

  Future<String> _adminId() async {
    try {
      final session = await SessionService.getSession();
      if (session != null && session.role == UserRole.admin.name) {
        return session.userId;
      }
    } catch (_) {}
    return '';
  }

  void _snack(String message, Color color) {
    adminSnack(context, message, color);
  }

  void _confirmSuspend(Map<String, dynamic> s) async {
    final name = (s['full_name'] ?? '').toString();
    final yes = await showAdminConfirm(
      context,
      title: 'Suspend Student?',
      message:
          'Are you sure you want to suspend $name? This student will not be able to log in until their account is unsuspended.',
      confirmLabel: 'Suspend Student',
      danger: true,
    );
    if (yes != true) return;
    await _applyStatus(s, suspended: true);
  }

  void _confirmUnsuspend(Map<String, dynamic> s) async {
    final name = (s['full_name'] ?? '').toString();
    final yes = await showAdminConfirm(
      context,
      title: 'Unsuspend Student Account?',
      message: 'Do you want to restore access for $name?',
      confirmLabel: 'Unsuspend Student',
    );
    if (yes != true) return;
    await _applyStatus(s, suspended: false);
  }

  Future<void> _applyStatus(
    Map<String, dynamic> s, {
    required bool suspended,
  }) async {
    setState(() => _isWorking = true);
    try {
      final adminId = await _adminId();
      await _authService.setStudentStatus(
        studentId: s['id'].toString(),
        suspended: suspended,
        adminId: adminId,
      );
      await _fetchStudents();
      _snack(
        suspended
            ? 'Student suspended.'
            : 'Access restored. Student is active again.',
        suspended ? Canaan.danger : Canaan.teal,
      );
    } catch (e) {
      _snack('Could not update status. Please try again.', Canaan.danger);
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar(
        'Student Suspension',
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
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AdminSearchBar(
                  controller: _searchController,
                  hint: 'Search students',
                  onChanged: (v) => setState(() => _searchQuery = v),
                  onClear: _searchQuery.isNotEmpty
                      ? () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        }
                      : null,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (v, l) in [
                      ('all', 'All'),
                      ('active', 'Active'),
                      ('suspended', 'Suspended'),
                    ])
                      ChoiceChip(
                        label: Text(l,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Canaan.semi(12.5,
                                color: _statusFilter == v
                                    ? Colors.white
                                    : Canaan.body)),
                        selected: _statusFilter == v,
                        onSelected: (_) =>
                            setState(() => _statusFilter = v),
                        selectedColor: Canaan.royal,
                        backgroundColor: Canaan.card,
                        side: const BorderSide(color: Canaan.border),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20)),
                        showCheckmark: false,
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (!_isLoading) _summaryRow(),
          Expanded(
            child: _isLoading
                ? const AdminLoading()
                : _loadFailed && _allStudents.isEmpty
                    ? SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: AdminErrorState(
                          message:
                              'Could not load students. Check your connection and try again.',
                          onRetry: _fetchStudents,
                        ),
                      )
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _studentListFor(_sections[0]),
                          _studentListFor(_sections[1]),
                          _studentListFor(_sections[2]),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow() {
    final total = _allStudents.where((s) {
      final sec = (s['section'] ?? '').toString().trim().toLowerCase();
      return sec.isEmpty || sec == _currentSection;
    }).length;
    final suspended = _countStatus(_currentSection, suspended: true);
    final active = total - suspended;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: Row(
        children: [
          Expanded(
            child: StatCard(
              label: 'Total Students',
              value: '$total',
              icon: Icons.groups_rounded,
              color: Canaan.violet,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: StatCard(
              label: 'Active Students',
              value: '$active',
              icon: Icons.check_circle_rounded,
              color: Canaan.teal,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: StatCard(
              label: 'Suspended Students',
              value: '$suspended',
              icon: Icons.block_rounded,
              color: Canaan.danger,
            ),
          ),
        ],
      ),
    );
  }

  Widget _studentListFor(String section) {
    final items = _visibleFor(section);
    if (items.isEmpty) {
      return SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: AdminEmpty(
          icon: Icons.school_rounded,
          title: 'No students in this section.',
          subtitle: _statusFilter != 'all'
              ? 'Try changing the status filter.'
              : null,
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      itemCount: items.length,
      itemBuilder: (_, i) {
        final s = items[i];
        final suspended = AuthService.isSuspended(s);
        final name = (s['full_name'] ?? '').toString();
        final username = (s['username'] ?? '').toString();
        final photo = (s['photo_url'] ?? '').toString();
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: PersonTile(
            name: name,
            photoUrl: photo,
            avatarColor: suspended ? Canaan.danger : Canaan.royal,
            meta: [tileMeta(username)],
            pills: [
              StatusPill(
                text: _prettySection((s['section'] ?? '').toString()),
                color: Canaan.royal,
              ),
              StatusPill(
                text: suspended ? 'Suspended' : 'Active',
                color: suspended ? Canaan.danger : Canaan.teal,
              ),
            ],
            trailing: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: MiniAction(
                label: _isWorking
                    ? 'Wait'
                    : (suspended ? 'Unsuspend' : 'Suspend'),
                icon: suspended
                    ? Icons.check_circle_rounded
                    : Icons.block_rounded,
                color: suspended ? Canaan.teal : Canaan.danger,
                onTap: _isWorking
                    ? () {}
                    : () => suspended
                        ? _confirmUnsuspend(s)
                        : _confirmSuspend(s),
              ),
            ),
          ),
        );
      },
    );
  }
}

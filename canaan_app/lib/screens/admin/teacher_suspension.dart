import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/auth_service.dart';
import '../../services/leave_service.dart';
import '../../services/session_service.dart';
import '../../widgets/admin_premium.dart';
import '../../widgets/call_confirmation_popup.dart';

/// Admin → Teachers → Teacher Suspension.
///
/// Suspend / restore teacher accounts. Suspended teachers cannot log
/// in (blocked at authentication + session checks). Nothing is ever
/// deleted — only the `status` access flag changes.
class TeacherSuspension extends StatefulWidget {
  const TeacherSuspension({super.key});

  @override
  State<TeacherSuspension> createState() => _TeacherSuspensionState();
}

class _TeacherSuspensionState extends State<TeacherSuspension>
    with SingleTickerProviderStateMixin {
  final _client = Supabase.instance.client;
  final _authService = AuthService();
  late TabController _tabController;
  final _searchController = TextEditingController();

  static const _sections = ['sub-junior', 'junior', 'senior'];

  List<Map<String, dynamic>> _allTeachers = [];
  String _searchQuery = '';
  String _statusFilter = 'all'; // all|active|suspended
  bool _isLoading = true;
  bool _isWorking = false;
  bool _fetching = false;
  bool _loadFailed = false;
  int _lastTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_onTabChanged);
    _fetchTeachers();
  }

  void _onTabChanged() {
    // TabController fires on every animation tick — only rebuild
    // when the selected tab actually changes, otherwise each swipe
    // triggers dozens of setStates and freezes the UI.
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

  Future<void> _fetchTeachers() async {
    if (_fetching) return;
    _fetching = true;
    if (mounted) setState(() => _isLoading = true);
    try {
      final data = await _client
          .from('teachers')
          .select('id, full_name, email, phone, section, username, status')
          .order('full_name');
      if (mounted) {
        setState(() {
          _allTeachers = List<Map<String, dynamic>>.from(data);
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
    } finally {
      _fetching = false;
    }
  }

  String get _currentSection => _sections[_tabController.index];

  String _prettySection(String section) {
    if (section == 'sub-junior') return 'Sub Junior';
    if (section.isEmpty) return section;
    return section[0].toUpperCase() + section.substring(1);
  }

  /// Normalized section match so casing/format differences in stored
  /// rows can never blank out a tab.
  List<Map<String, dynamic>> _visibleFor(String section) {
    final q = _searchQuery.toLowerCase();
    final want = LeaveService.normalizeSection(section);
    return _allTeachers.where((t) {
      final teacherSection = LeaveService.normalizeSection(
          (t['section'] ?? '').toString());
      // Include teachers with no assigned section in every tab so they
      // are never hidden from suspension management.
      if (teacherSection.isNotEmpty && teacherSection != want) {
        return false;
      }
      final suspended = AuthService.isSuspended(t);
      if (_statusFilter == 'active' && suspended) return false;
      if (_statusFilter == 'suspended' && !suspended) return false;
      if (q.isEmpty) return true;
      final name = (t['full_name'] ?? '').toString().toLowerCase();
      final email = (t['email'] ?? '').toString().toLowerCase();
      final phone = (t['phone'] ?? '').toString().toLowerCase();
      final username = (t['username'] ?? '').toString().toLowerCase();
      return name.contains(q) ||
          email.contains(q) ||
          phone.contains(q) ||
          username.contains(q);
    }).toList();
  }

  int _countStatus(String section, {required bool suspended}) {
    return _allTeachers.where((t) {
      final sec = LeaveService.normalizeSection((t['section'] ?? '').toString());
      final want = LeaveService.normalizeSection(section);
      final inSection = section == 'all' || sec == want;
      final isSusp = AuthService.isSuspended(t);
      return inSection && (suspended ? isSusp : !isSusp);
    }).length;
  }

  void _snack(String message, Color color) {
    adminSnack(context, message, color);
  }

  void _confirmSuspend(Map<String, dynamic> t) async {
    final yes = await showAdminConfirm(
      context,
      title: 'Suspend Teacher?',
      message:
          'Are you sure you want to suspend this teacher? This teacher will no longer be able to log in until their account is restored.',
      confirmLabel: 'Suspend Teacher',
      danger: true,
    );
    if (yes != true) return;
    await _applyStatus(t, suspended: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar(
        'Teacher Suspension',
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
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: AdminHeader(
              icon: Icons.block_rounded,
              title: 'Teacher Suspension',
              subtitle: 'Suspend or restore teacher accounts.',
              accent: Canaan.danger,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Row(
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 170),
                  child: AdminCard(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    radius: 14,
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _statusFilter,
                        style: Canaan.semi(13),
                        dropdownColor: Colors.white,
                        items: const [
                          DropdownMenuItem(
                              value: 'all', child: Text('All')),
                          DropdownMenuItem(
                              value: 'active', child: Text('Active')),
                          DropdownMenuItem(
                              value: 'suspended', child: Text('Suspended')),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            setState(() => _statusFilter = v);
                          }
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AdminSearchBar(
                    controller: _searchController,
                    hint: 'Search teachers...',
                    onChanged: (v) => setState(() => _searchQuery = v),
                    onClear: _searchQuery.isNotEmpty
                        ? () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          }
                        : null,
                  ),
                ),
              ],
            ),
          ),
          if (!_isLoading) _summaryRow(),
          Expanded(
            child: _isLoading
                ? const AdminLoading()
                : _loadFailed && _allTeachers.isEmpty
                    ? SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: AdminErrorState(
                          message:
                              'Could not load teachers. Check your connection and try again.',
                          onRetry: _fetchTeachers,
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

  Widget _summaryRow() {
    final want = LeaveService.normalizeSection(_currentSection);
    final total = _allTeachers
        .where((t) =>
            LeaveService.normalizeSection((t['section'] ?? '').toString()) ==
            want)
        .length;
    final suspended = _countStatus(_currentSection, suspended: true);
    final active = total - suspended;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Row(
        children: [
          Expanded(
              child: StatCard(
                  label: 'Total Teachers',
                  value: '$total',
                  icon: Icons.groups_rounded,
                  color: Canaan.violet)),
          const SizedBox(width: 10),
          Expanded(
              child: StatCard(
                  label: 'Active Teachers',
                  value: '$active',
                  icon: Icons.check_circle_rounded,
                  color: Canaan.teal)),
          const SizedBox(width: 10),
          Expanded(
              child: StatCard(
                  label: 'Suspended Teachers',
                  value: '$suspended',
                  icon: Icons.block_rounded,
                  color: Canaan.danger)),
        ],
      ),
    );
  }

  Widget _teacherListFor(String section) {
    final items = _visibleFor(section);
    if (items.isEmpty) {
      return const SingleChildScrollView(
        padding: EdgeInsets.all(20),
        child: AdminEmpty(
          icon: Icons.co_present_rounded,
          title: 'No teachers found in this section.',
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      itemCount: items.length,
      itemBuilder: (_, i) {
        final t = items[i];
        final suspended = AuthService.isSuspended(t);
        final name = (t['full_name'] ?? '').toString();
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AdminCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    PersonAvatar(
                      name: name,
                      color:
                          suspended ? Canaan.danger : Canaan.royal,
                      radius: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Canaan.semi(15)),
                          const SizedBox(height: 2),
                          Text((t['email'] ?? '').toString(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Canaan.meta(12)),
                        ],
                      ),
                    ),
                    StatusPill(
                      text: suspended ? 'Suspended' : 'Active',
                      color:
                          suspended ? Canaan.danger : Canaan.teal,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _phoneInfoLine('Phone', (t['phone'] ?? '').toString()),
                _infoLine('Section', _prettySection((t['section'] ?? '').toString())),
                _infoLine('Username', (t['username'] ?? '').toString()),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: _isWorking
                        ? null
                        : () => suspended
                            ? _confirmUnsuspend(t)
                            : _confirmSuspend(t),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: suspended
                          ? Canaan.teal
                          : Canaan.danger,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Canaan.muted,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    child: Text(
                        suspended ? 'Unsuspend Teacher' : 'Suspend Teacher',
                        style: GoogleFonts.poppins(
                            fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _infoLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(label, style: Canaan.meta(12.5)),
          ),
          Expanded(
            child: Text(value.isEmpty ? '—' : value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Canaan.semi(12.5)),
          ),
        ],
      ),
    );
  }

  /// Clickable phone info line for the suspension screen.
  Widget _phoneInfoLine(String label, String value) {
    final hasNumber = value.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(label, style: Canaan.meta(12.5)),
          ),
          Expanded(
            child: hasNumber
                ? InkWell(
                    onTap: () =>
                        showCallConfirmationPopup(context, phoneNumber: value),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.phone_rounded,
                              size: 16, color: Canaan.royal),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(value,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Canaan.semi(12.5,
                                    color: Canaan.royal)),
                          ),
                        ],
                      ),
                    ),
                  )
                : Text(value.isEmpty ? '—' : value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Canaan.semi(12.5)),
          ),
        ],
      ),
    );
  }

  void _confirmUnsuspend(Map<String, dynamic> t) async {
    final yes = await showAdminConfirm(
      context,
      title: 'Restore Teacher Account?',
      message: 'This teacher will be allowed to log in again.',
      confirmLabel: 'Unsuspend Teacher',
    );
    if (yes != true) return;
    await _applyStatus(t, suspended: false);
  }

  Future<void> _applyStatus(Map<String, dynamic> t,
      {required bool suspended}) async {
    setState(() => _isWorking = true);
    try {
      final adminId = await _adminId();
      await _authService.setTeacherStatus(
        teacherId: t['id'].toString(),
        suspended: suspended,
        adminId: adminId,
      );
      await _fetchTeachers();
      _snack(
        suspended
            ? 'Teacher suspended. Login blocked.'
            : 'Access restored. Teacher is active again.',
        suspended ? Canaan.danger : Canaan.teal,
      );
    } catch (e) {
      _snack('Could not update status. Please try again.', Canaan.danger);
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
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
}

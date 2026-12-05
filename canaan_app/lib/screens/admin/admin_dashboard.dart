import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/auth_service.dart';
import '../../services/complaint_service.dart';
import '../../services/credential_service.dart';
import '../../services/language_service.dart';
import '../../services/notification_navigation.dart';
import '../../services/notification_service.dart';
import '../../services/android_notification_service.dart';
import '../../services/password_reset_service.dart';
import '../../services/seen_store.dart';
import '../../services/session_service.dart';
import '../../services/attendance_warning_service.dart';
import '../../widgets/about_canaan.dart';
import '../../widgets/admin_premium.dart';
import '../../widgets/animations.dart';
import '../../widgets/app_sidebar.dart';
import '../../widgets/dashboard_design.dart';
import '../../screens/app_update_popup.dart';
import '../../screens/profile_page.dart';
import '../../screens/settings_page.dart';
import '../../widgets/notification_bell.dart';
import '../../widgets/notification_permission_popup.dart';
import 'student_management.dart';
import 'teacher_management.dart';
import 'management_screen.dart';
import 'authentication.dart';
import 'prayer_requests.dart';
import 'attendance_warnings.dart';

class AdminDashboard extends StatefulWidget {
  final String fullName;
  const AdminDashboard({super.key, required this.fullName});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard>
    with WidgetsBindingObserver {
  final _client = Supabase.instance.client;

  int _teacherCount = 0;
  int _studentCount = 0;
  Map<String, int> _teacherSections = {};
  Map<String, int> _studentSections = {};
  bool _isLoading = true;
  int _leavePending = 0;
  int _authPending = 0;
  int _complaintPending = 0;

  // Analytics state (all best-effort — failures leave zeros/empty).
  int _presentToday = 0;
  int _absentToday = 0;
  int _activeEvents = 0;
  List<String> _attLabels = [];
  List<double> _attPresent = [];
  List<String> _teaLabels = [];
  List<double> _teaPresent = [];
  List<double> _memoryScores = [];
  List<String> _memoryLabels = [];
  String _notifUserId = '';
  final List<StreamSubscription> _realtimeSubs = [];
  final _updatePopups = AppUpdatePopupWatcher();
  Timer? _fetchDebounce;
  Timer? _analyticsDebounce;
  Timer? _badgeDebounce;
  bool _fetching = false;
  bool _loadingAnalytics = false;
  bool _loadingBadges = false;
  bool _needsRefresh = false;

  @override
  void initState() {
    super.initState();
    _fetchAll();
    _subscribeToChanges();
    _loadNotifIdentity();
    WidgetsBinding.instance.addObserver(this);
    _initAndroidNotifications();
  }

  /// Initialize Android phone notifications: check permission, start
  /// realtime listener, and handle any pending notification from a
  /// closed-app launch.
  Future<void> _initAndroidNotifications() async {
    await AndroidNotificationService.instance.initialize();

    // Handle notification tap from closed-app launch.
    final pending = AndroidNotificationService.instance
        .takePendingNotification();
    if (pending != null && mounted) {
      // Small delay to ensure the scaffold is ready.
      await Future.delayed(const Duration(milliseconds: 500));
      if (!mounted) return;
      await _navigateToNotification(pending, role: 'admin');
    }

    // Start realtime listener for new notification recipients.
    final userId = _notifUserId.isNotEmpty ? _notifUserId : '';
    if (userId.isNotEmpty) {
      AndroidNotificationService.instance.startRealtimeListener(
        userId,
        'admin',
      );
    }

    // Check permission and show popup if needed.
    final shouldShow =
        await AndroidNotificationService.instance.shouldShowPermissionPopup();
    if (shouldShow && mounted) {
      await _showPermissionPopup();
    }
  }

  /// Show the notification permission popup.
  Future<void> _showPermissionPopup() async {
    final granted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const NotificationPermissionPopup(),
    );
    if (granted == true) {
      await AndroidNotificationService.instance
          .requestNotificationPermission();
    } else {
      await AndroidNotificationService.instance.markPermissionPopupShown();
    }
  }

  /// Navigate to the page referenced by a phone notification tap.
  Future<void> _navigateToNotification(
    AppNotification notification, {
    required String role,
  }) async {
    await NotificationNavigation.handleTap(
      context,
      role: role,
      notification: notification,
      fullName: widget.fullName,
      section: null,
      teacherId: '',
      teacherName: '',
      adminName: widget.fullName,
    );
  }

  /// Resolves the logged-in admin's row id for the notification bell.
  /// Falls back to an `admin` table lookup by name: on shared devices
  /// the single saved session may belong to another role's last login.
  Future<void> _loadNotifIdentity() async {
    try {
      final session = await SessionService.getSession();
      if (!mounted) return;
      final role = (session?.role ?? '').trim().toLowerCase();
      if (session != null &&
          role == UserRole.admin.name &&
          session.userId.isNotEmpty) {
        setState(() => _notifUserId = session.userId);
        LanguageService.bind(role: 'admin', userId: session.userId);
        return;
      }
    } catch (_) {}
    try {
      final rows = await _client
          .from('admin')
          .select('id')
          .eq('full_name', widget.fullName)
          .limit(1);
      final list = List<Map<String, dynamic>>.from(rows);
      if (list.isNotEmpty && mounted) {
        final id = (list.first['id'] ?? '').toString();
        if (id.isNotEmpty) setState(() => _notifUserId = id);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AndroidNotificationService.instance.stopRealtimeListener();
    _updatePopups.dispose();
    _fetchDebounce?.cancel();
    _analyticsDebounce?.cancel();
    _badgeDebounce?.cancel();
    for (final s in _realtimeSubs) {
      s.cancel();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      // App returned to foreground (e.g. from Android package installer).
      // Refresh installed version and re-check whether update popup
      // should still be shown.
      _updatePopups.refresh();
    }
  }

  void _scheduleFetchAll() {
    _fetchDebounce?.cancel();
    _fetchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      // Dashboard is covered by a pushed page (e.g. Teacher Suspension
      // or Teacher Tasks): do ZERO heavy work now — just remember to
      // refresh when the user comes back. This stops the background
      // query storms that froze the UI during navigation.
      if (!_isCurrentRoute()) {
        _needsRefresh = true;
        return;
      }
      _fetchAll();
    });
  }

  void _scheduleAnalytics() {
    _analyticsDebounce?.cancel();
    _analyticsDebounce = Timer(const Duration(milliseconds: 1000), () {
      if (!mounted) return;
      if (!_isCurrentRoute()) {
        _needsRefresh = true;
        return;
      }
      _loadAnalytics();
    });
  }

  void _scheduleBadges() {
    _badgeDebounce?.cancel();
    _badgeDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      if (!_isCurrentRoute()) {
        _needsRefresh = true;
        return;
      }
      _loadPendingBadges();
    });
  }

  bool _isCurrentRoute() {
    try {
      final route = ModalRoute.of(context);
      return route == null || route.isCurrent;
    } catch (_) {
      return true;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Returning from a pushed page: catch up on anything missed
    // while we were covered.
    if (_needsRefresh && mounted) {
      _needsRefresh = false;
      _fetchAll();
    }
  }

  void _subscribeToChanges() {
    void watch(String table, Future<void> Function() onData,
        void Function() schedule) {
      try {
        _realtimeSubs.add(_client
            .from(table)
            .stream(primaryKey: ['id'])
            .listen((_) {
              if (!mounted) return;
              schedule();
            }, onError: (_) {}));
      } catch (_) {}
    }
    watch('admin', _fetchAll, _scheduleFetchAll);
    watch('teachers', _fetchAll, _scheduleFetchAll);
    watch('students', _fetchAll, _scheduleFetchAll);
    watch('attendance_reports', _fetchAll, _scheduleFetchAll);
    // Recompute attendance warnings whenever attendance data changes.
    _realtimeSubs.add(_client
        .from('attendance_reports')
        .stream(primaryKey: ['id'])
        .listen((_) {
      if (!mounted) return;
      recomputeAndNotifyAttendanceWarnings();
    }, onError: (_) {}));
    watch('teacher_attendance', _loadAnalytics, _scheduleAnalytics);
    watch('events', _loadAnalytics, _scheduleAnalytics);
    for (final t in [
      'recitation_sub_junior',
      'recitation_junior',
      'recitation_senior'
    ]) {
      watch(t, _loadAnalytics, _scheduleAnalytics);
    }
    // Live pending-action badges.
    watch('student_leave_applications', _loadPendingBadges, _scheduleBadges);
    watch('password_reset_requests', _loadPendingBadges, _scheduleBadges);
    watch('credential_change_requests', _loadPendingBadges, _scheduleBadges);
    watch('alerts', _loadPendingBadges, _scheduleBadges);
    watch('complaints', _loadPendingBadges, _scheduleBadges);
    // App-update popup when a newer version is published.
    _updatePopups.start(context);
  }

  /// Red badges for work waiting on the Admin.
  Future<void> _loadPendingBadges() async {
    if (!mounted || _loadingBadges) return;
    _loadingBadges = true;
    try {
      final results = await Future.wait([
        () async {
          try {
            final rows = await _client
                .from('student_leave_applications')
                .select('id')
                .eq('status', 'pending')
                .limit(500);
            return (rows as List).length;
          } catch (_) {
            return 0;
          }
        }(),
        () async {
          var n = 0;
          try {
            final rows = await _client
                .from('password_reset_requests')
                .select('id')
                .eq('status', PasswordResetService.statusPending)
                .limit(500);
            n += (rows as List).length;
          } catch (_) {}
          try {
            final rows = await _client
                .from('credential_change_requests')
                .select('id')
                .eq('status', CredentialService.statusPending)
                .limit(500);
            n += (rows as List).length;
          } catch (_) {}
          return n;
        }(),
        () async {
          try {
            return await ComplaintService.pendingCount();
          } catch (_) {
            return 0;
          }
        }(),
      ]);
      if (!mounted) return;
      setState(() {
        _leavePending = results[0];
        _authPending = results[1];
        _complaintPending = results[2];
      });
    } catch (_) {}
    finally {
      _loadingBadges = false;
    }
  }

  Future<void> _fetchAll() async {
    if (_fetching) return;
    _fetching = true;
    try {
      final teacherRes =
          await _client.from('teachers').select('section').limit(2000);
      if (!mounted) return;
      final studentRes =
          await _client.from('students').select('section').limit(2000);

      final tSections = <String, int>{};
      for (final t in teacherRes) {
        final s = t['section'] ?? 'Unknown';
        tSections[s] = (tSections[s] ?? 0) + 1;
      }

      final sSections = <String, int>{};
      for (final s in studentRes) {
        final sec = s['section'] ?? 'Unknown';
        sSections[sec] = (sSections[sec] ?? 0) + 1;
      }

      if (mounted) {
        setState(() {
          _teacherCount = teacherRes.length;
          _studentCount = studentRes.length;
          _teacherSections = tSections;
          _studentSections = sSections;
          _isLoading = false;
        });
        _scheduleBadges();
        _scheduleAnalytics();
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    } finally {
      _fetching = false;
    }
  }

  /// Best-effort analytics from live Supabase data. Any failing query
  /// simply leaves its chart empty — the dashboard never breaks.
  Future<void> _loadAnalytics() async {
    if (!mounted || _loadingAnalytics) return;
    _loadingAnalytics = true;
    try {
      // -- Student attendance trend: last 6 session dates ---------------
      List<String> attLabels = [];
      List<double> attPresent = [];
      int presentToday = 0;
      int absentToday = 0;
      try {
        final rows = await _client
            .from('attendance_reports')
            .select('date, present_count, absent_count')
            .order('date', ascending: false)
            .limit(60);
        final byDate = <String, List<int>>{};
        for (final r in (rows as List)) {
          final d = (r['date'] ?? '').toString().split('T').first;
          if (d.isEmpty) continue;
          final p = (r['present_count'] as num?)?.toInt() ?? 0;
          final a = (r['absent_count'] as num?)?.toInt() ?? 0;
          byDate.putIfAbsent(d, () => [0, 0]);
          byDate[d]![0] += p;
          byDate[d]![1] += a;
        }
        final dates = byDate.keys.toList()..sort();
        final last = dates.length > 6 ? dates.sublist(dates.length - 6) : dates;
        for (final d in last) {
          final p = byDate[d]![0];
          final a = byDate[d]![1];
          final t = p + a;
          attLabels.add(_shortDate(d));
          attPresent.add(t == 0 ? 0 : (p * 100 / t));
        }
        if (dates.isNotEmpty) {
          presentToday = byDate[dates.last]![0];
          absentToday = byDate[dates.last]![1];
        }
      } catch (_) {}

      // -- Teacher attendance trend: last 6 dates -------------------------
      List<String> teaLabels = [];
      List<double> teaPresent = [];
      try {
        final rows = await _client
            .from('teacher_attendance')
            .select('date, status')
            .order('date', ascending: false)
            .limit(300);
        final byDate = <String, List<int>>{};
        for (final r in (rows as List)) {
          final d = (r['date'] ?? '').toString().split('T').first;
          if (d.isEmpty) continue;
          final present =
              (r['status'] ?? '').toString().trim().toLowerCase() != 'absent';
          byDate.putIfAbsent(d, () => [0, 0]);
          if (present) {
            byDate[d]![0]++;
          } else {
            byDate[d]![1]++;
          }
        }
        final dates = byDate.keys.toList()..sort();
        final last = dates.length > 6 ? dates.sublist(dates.length - 6) : dates;
        for (final d in last) {
          final p = byDate[d]![0];
          final t = p + byDate[d]![1];
          teaLabels.add(_shortDate(d));
          teaPresent.add(t == 0 ? 0 : (p * 100 / t));
        }
      } catch (_) {}

      // -- Memory verse performance per section ----------------------------
      List<double> memScores = [];
      List<String> memLabels = [];
      try {
        const tables = [
          ('sub-junior', 'recitation_sub_junior', 'Sub'),
          ('junior', 'recitation_junior', 'Junior'),
          ('senior', 'recitation_senior', 'Senior'),
        ];
        for (final (_, table, label) in tables) {
          try {
            final rows = await _client
                .from(table)
                .select('status')
                .order('date', ascending: false)
                .limit(400);
            var recited = 0;
            var half = 0;
            var total = 0;
            for (final r in (rows as List)) {
              final st =
                  (r['status'] ?? '').toString().trim().toLowerCase();
              if (st == 'recited') {
                recited++;
                total++;
              } else if (st == 'half_recited') {
                half++;
                total++;
              } else if (st == 'not_recited') {
                total++;
              }
            }
            if (total > 0) {
              memLabels.add(label);
              memScores.add((recited * 100 + half * 50) / total);
            }
          } catch (_) {}
        }
      } catch (_) {}

      // -- Active events (today or later) ----------------------------------
      var activeEvents = 0;
      try {
        final now = DateTime.now();
        final today =
            '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
        final rows =
            await _client.from('events').select('event_date').gte('event_date', today).limit(200);
        activeEvents = (rows as List).length;
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _attLabels = attLabels;
        _attPresent = attPresent;
        _teaLabels = teaLabels;
        _teaPresent = teaPresent;
        _memoryLabels = memLabels;
        _memoryScores = memScores;
        _presentToday = presentToday;
        _absentToday = absentToday;
        _activeEvents = activeEvents;
      });
    } catch (_) {}
    finally {
      _loadingAnalytics = false;
    }
  }

  String _shortDate(String yyyyMmDd) {
    final parts = yyyyMmDd.split('-');
    if (parts.length != 3) return yyyyMmDd;
    return '${parts[2].replaceFirst(RegExp(r'^0'), '')}/${parts[1].replaceFirst(RegExp(r'^0'), '')}';
  }

  String _splitSubtitle(Map<String, int> sections) {
    final sub = sections['sub-junior'] ?? 0;
    final jun = sections['junior'] ?? 0;
    final sen = sections['senior'] ?? 0;
    return trp('dash_split',
        {'a': '$sub', 'b': '$jun', 'c': '$sen'});
  }

  void _openProfile() {
    Navigator.push(
      context,
      SlidePageRoute(
          page: ProfilePage(
        role: 'admin',
        fallbackName: widget.fullName,
        userId: _notifUserId.trim().isEmpty ? null : _notifUserId.trim(),
      )),
    );
  }

  void _openSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsPage(
          role: 'admin',
          userId: _notifUserId,
          fullName: widget.fullName,
          gradient: DashColors.adminGradient,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pendingApprovals = _leavePending + _authPending + _complaintPending;

    return Scaffold(
      backgroundColor: Canaan.bg,
      drawer: CanaanSidebar(
        gradient: DashColors.adminGradient,
        fullName: widget.fullName,
        roleLabel: tr('role_admin'),
        role: 'admin',
        userId: _notifUserId,
      ),
      body: LangBuilder(
        builder: (_) => RefreshIndicator(
        onRefresh: _fetchAll,
        color: Canaan.royal,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              expandedHeight: 252,
              floating: false,
              pinned: true,
              elevation: 0,
              backgroundColor: Canaan.navy,
              leading: Builder(
                builder: (ctx) => IconButton(
                  icon: const Icon(Icons.menu_rounded),
                  color: Colors.white,
                  tooltip: 'Menu',
                  onPressed: () => Scaffold.of(ctx).openDrawer(),
                ),
              ),
              flexibleSpace: FlexibleSpaceBar(
                background: Container(
                  color: Canaan.navy,
                  child: SafeArea(
                    child: Padding(
                      padding:
                          const EdgeInsets.fromLTRB(20, 56, 20, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius:
                                      BorderRadius.circular(14),
                                ),
                                child: ClipRRect(
                                  borderRadius:
                                      BorderRadius.circular(8),
                                  child: Image.asset(
                                    'images/canaan logo.png',
                                    width: 38,
                                    height: 38,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, _, _) =>
                                        const Icon(
                                            Icons.church_rounded,
                                            size: 34,
                                            color: Canaan.navy),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(tr('misc_welcome_back'),
                                        maxLines: 1,
                                        overflow:
                                            TextOverflow.ellipsis,
                                        style: GoogleFonts.poppins(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                            color: Colors.white.withValues(
                                                alpha: 0.8))),
                                    Text(widget.fullName,
                                        maxLines: 1,
                                        overflow:
                                            TextOverflow.ellipsis,
                                        style: GoogleFonts.poppins(
                                            fontSize: 20,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                            height: 1.2)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 5),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(
                                      alpha: 0.14),
                                  borderRadius:
                                      BorderRadius.circular(20),
                                ),
                                child: Text(tr('role_admin'),
                                    style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white)),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(dashTodayLabel(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        color: Colors.white.withValues(
                                            alpha: 0.75))),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              actions: [
                NotificationBell(
                  userId: _notifUserId,
                  role: 'admin',
                  gradient: DashColors.adminGradient,
                  onNotificationTap: (n) =>
                      NotificationNavigation.handleTap(
                    context,
                    role: 'admin',
                    notification: n,
                    fullName: widget.fullName,
                    adminName: widget.fullName,
                  ),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.account_circle_rounded,
                      color: Colors.white),
                  tooltip: 'Profile',
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  onSelected: (v) {
                    if (v == 'profile') {
                      _openProfile();
                    } else if (v == 'settings') {
                      _openSettings();
                    } else if (v == 'about') {
                      showAboutCanaan(context);
                    } else if (v == 'logout') {
                      confirmLogout(context);
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'profile',
                      child: Row(children: [
                        const Icon(Icons.person_rounded,
                            color: Canaan.navy, size: 19),
                        const SizedBox(width: 10),
                        Text(tr('nav_profile'),
                            style: GoogleFonts.poppins(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: Canaan.ink)),
                      ]),
                    ),
                    PopupMenuItem(
                      value: 'settings',
                      child: Row(children: [
                        const Icon(Icons.settings_rounded,
                            color: Canaan.navy, size: 19),
                        const SizedBox(width: 10),
                        Text(tr('nav_settings'),
                            style: GoogleFonts.poppins(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: Canaan.ink)),
                      ]),
                    ),
                    PopupMenuItem(
                      value: 'about',
                      child: Row(children: [
                        const Icon(Icons.church_rounded,
                            color: Canaan.navy, size: 19),
                        const SizedBox(width: 10),
                        Text(tr('nav_about'),
                            style: GoogleFonts.poppins(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: Canaan.ink)),
                      ]),
                    ),
                    const PopupMenuDivider(),
                    PopupMenuItem(
                      value: 'logout',
                      child: Row(children: [
                        const Icon(Icons.logout_rounded,
                            color: Canaan.danger, size: 19),
                        const SizedBox(width: 10),
                        Text(tr('out_go'),
                            style: GoogleFonts.poppins(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: Canaan.danger)),
                      ]),
                    ),
                  ],
                ),
              ],
            ),
            SliverToBoxAdapter(
              child: _isLoading
                  ? const AdminLoading(topPadding: 90)
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FadeInSlide(
                              index: 0,
                              child: SectionTitle(tr('dash_overview'),
                                  trailing: Text(dashTodayLabel(),
                                      style: GoogleFonts.poppins(
                                          fontSize: 11.5,
                                          color: Canaan.muted)))),
                          const SizedBox(height: 12),
                          FadeInSlide(
                            index: 1,
                            child: GridView.count(
                              shrinkWrap: true,
                              physics:
                                  const NeverScrollableScrollPhysics(),
                              crossAxisCount: 3,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                              mainAxisExtent: 148,
                              children: [
                                StatCard(
                                  label: tr('dash_students'),
                                  value: '$_studentCount',
                                  subtitle:
                                      _splitSubtitle(_studentSections),
                                  icon: Icons.school_rounded,
                                  color: Canaan.teal,
                                  onTap: () => Navigator.push(
                                      context,
                                      SlidePageRoute(
                                          page:
                                              const StudentManagement())),
                                ),
                                StatCard(
                                  label: tr('dash_teachers'),
                                  value: '$_teacherCount',
                                  subtitle:
                                      _splitSubtitle(_teacherSections),
                                  icon: Icons.co_present_rounded,
                                  color: Canaan.warning,
                                  onTap: () => Navigator.push(
                                      context,
                                      SlidePageRoute(
                                          page:
                                              const TeacherManagement())),
                                ),
                                StatCard(
                                  label: tr('stat_present_today'),
                                  value: '$_presentToday',
                                  subtitle: tr('c_today'),
                                  icon: Icons.check_circle_rounded,
                                  color: Canaan.royal,
                                ),
                                StatCard(
                                  label: tr('stat_absent_today'),
                                  value: '$_absentToday',
                                  subtitle: tr('c_today'),
                                  icon: Icons.cancel_rounded,
                                  color: Canaan.danger,
                                ),
                                StatCard(
                                  label: tr('stat_pending_approvals'),
                                  value: '$pendingApprovals',
                                  subtitle: tr('stat_pending_approvals_sub'),
                                  icon: Icons.pending_actions_rounded,
                                  color: Canaan.amberDark,
                                  badge: SeenStore.badgeFor(
                                      pendingApprovals),
                                  onTap: () => Navigator.push(
                                      context,
                                      SlidePageRoute(
                                          page: ManagementScreen(
                                              adminName:
                                                  widget.fullName))),
                                ),
                                StatCard(
                                  label: tr('stat_active_events'),
                                  value: '$_activeEvents',
                                  subtitle: tr('stat_active_events_sub'),
                                  icon: Icons.event_rounded,
                                  color: Canaan.purple,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          FadeInSlide(
                              index: 2,
                              child: SectionTitle(tr('dash_analytics'))),
                          const SizedBox(height: 12),
                          FadeInSlide(
                            index: 3,
                            child: ChartCard(
                              title: tr('chart_student_attendance'),
                              subtitle:
                                  tr('chart_student_attendance_sub'),
                              child: AdminBars(
                                labels: _attLabels,
                                values: _attPresent,
                                color: Canaan.royal,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          FadeInSlide(
                            index: 4,
                            child: ChartCard(
                              title: tr('chart_teacher_attendance'),
                              subtitle:
                                  tr('chart_teacher_attendance_sub'),
                              child: AdminBars(
                                labels: _teaLabels,
                                values: _teaPresent,
                                color: Canaan.teal,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          FadeInSlide(
                            index: 5,
                            child: ChartCard(
                              title: tr('chart_section_distribution'),
                              subtitle: tr('chart_section_distribution_sub'),
                              child: AdminDonut(
                                slices: [
                                  DonutSlice(
                                      tr('sec_sub'),
                                      ((_studentSections[
                                                  'sub-junior']) ??
                                              0)
                                          .toDouble(),
                                      Canaan.purple),
                                  DonutSlice(
                                      tr('sec_jun'),
                                      ((_studentSections['junior']) ??
                                              0)
                                          .toDouble(),
                                      Canaan.royal),
                                  DonutSlice(
                                      tr('sec_sen'),
                                      ((_studentSections['senior']) ??
                                              0)
                                          .toDouble(),
                                      Canaan.teal),
                                ],
                                centerTop: '$_studentCount',
                                centerBottom: tr('dash_students'),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          FadeInSlide(
                            index: 6,
                            child: ChartCard(
                              title: tr('chart_memory_performance'),
                              subtitle:
                                  tr('chart_memory_performance_sub'),
                              child: AdminBars(
                                labels: _memoryLabels,
                                values: _memoryScores,
                                color: Canaan.purple,
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          FadeInSlide(
                              index: 7,
                              child: SectionTitle(
                                  tr('dash_by_section'))),
                          const SizedBox(height: 12),
                          FadeInSlide(
                            index: 8,
                            child: _SectionBreakdownCard(
                              title: tr('dash_teachers'),
                              icon: Icons.co_present_rounded,
                              color: Canaan.warning,
                              sections: _teacherSections,
                            ),
                          ),
                          const SizedBox(height: 12),
                          FadeInSlide(
                            index: 9,
                            child: _SectionBreakdownCard(
                              title: tr('dash_students'),
                              icon: Icons.school_rounded,
                              color: Canaan.teal,
                              sections: _studentSections,
                            ),
                          ),
                          const SizedBox(height: 20),
                          FadeInSlide(
                              index: 10,
                              child: SectionTitle(
                                  tr('dash_quick_links'))),
                          const SizedBox(height: 12),
                          FadeInSlide(
                            index: 11,
                            child: GridView.count(
                              shrinkWrap: true,
                              physics:
                                  const NeverScrollableScrollPhysics(),
                              crossAxisCount: 3,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                              mainAxisExtent: 132,
                              children: [
                                QuickGridCard(
                                  icon: Icons.school_rounded,
                                  label: tr('dash_students'),
                                  sub: '$_studentCount total',
                                  color: Canaan.teal,
                                  badge: SeenStore.badgeFor(
                                      _leavePending),
                                  onTap: () => Navigator.push(
                                      context,
                                      SlidePageRoute(
                                          page:
                                              const StudentManagement())).then(
                                      (_) => _loadPendingBadges()),
                                ),
                                QuickGridCard(
                                  icon: Icons.co_present_rounded,
                                  label: tr('dash_teachers'),
                                  sub: '$_teacherCount total',
                                  color: Canaan.warning,
                                  onTap: () => Navigator.push(
                                      context,
                                      SlidePageRoute(
                                          page:
                                              const TeacherManagement())),
                                ),
                                QuickGridCard(
                                  icon: Icons.settings_rounded,
                                  label: tr('nav_management'),
                                  sub: tr('dash_manage_sub'),
                                  color: Canaan.purple,
                                  badge: SeenStore.badgeFor(
                                      _complaintPending),
                                  onTap: () => Navigator.push(
                                      context,
                                      SlidePageRoute(
                                          page: ManagementScreen(
                                              adminName:
                                                  widget.fullName))),
                                ),
                                QuickGridCard(
                                  icon: Icons.lock_person_rounded,
                                  label: tr('nav_authentication'),
                                  sub: tr('dash_auth_sub'),
                                  color: Canaan.navy,
                                  badge: SeenStore.badgeFor(
                                      _authPending),
                                  onTap: () => Navigator.push(
                                      context,
                                      SlidePageRoute(
                                          page: AuthenticationPage(
                                              adminName:
                                                  widget.fullName))).then(
                                      (_) => _loadPendingBadges()),
                                ),
                                QuickGridCard(
                                  icon:
                                      Icons.volunteer_activism_rounded,
                                  label: tr('nav_prayer_request'),
                                  sub: tr('dash_prayer_sub'),
                                  color: Canaan.violet,
                                  onTap: () => Navigator.push(
                                      context,
                                      SlidePageRoute(
                                          page: AdminPrayerRequestPage(
                                              adminName:
                                                  widget.fullName))),
                                ),
                                QuickGridCard(
                                  icon: Icons.warning_rounded,
                                  label: tr('quick_attendance_warnings'),
                                  sub: tr('quick_attendance_warnings_sub'),
                                  color: Canaan.royal,
                                  onTap: () => Navigator.push(
                                      context,
                                      SlidePageRoute(
                                          page: const
                                              AdminAttendanceWarningsPage())),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

/// White card breaking a population down by Sub Junior / Junior / Senior
/// with slim horizontal progress bars.
class _SectionBreakdownCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final Map<String, int> sections;
  const _SectionBreakdownCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.sections,
  });

  @override
  Widget build(BuildContext context) {
    final sub = sections['sub-junior'] ?? 0;
    final jun = sections['junior'] ?? 0;
    final sen = sections['senior'] ?? 0;
    final maxVal = [sub, jun, sen].fold(1, (a, b) => a > b ? a : b);
    final total = sub + jun + sen;

    return AdminCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text('$title ${tr('dash_by_section')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: Canaan.ink)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text('$total',
                    style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: color)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _SectionBarRow(
              label: tr('sec_sub'), count: sub, max: maxVal, color: color),
          const SizedBox(height: 10),
          _SectionBarRow(
              label: tr('sec_jun'), count: jun, max: maxVal, color: color),
          const SizedBox(height: 10),
          _SectionBarRow(
              label: tr('sec_sen'), count: sen, max: maxVal, color: color),
        ],
      ),
    );
  }
}

class _SectionBarRow extends StatelessWidget {
  final String label;
  final int count;
  final int max;
  final Color color;
  const _SectionBarRow({
    required this.label,
    required this.count,
    required this.max,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final frac = max > 0 ? count / max : 0.0;
    return Row(
      children: [
        SizedBox(
          width: 82,
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: Canaan.muted)),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 9,
              child: Stack(
                children: [
                  Container(color: color.withValues(alpha: 0.14)),
                  FractionallySizedBox(
                    widthFactor: frac.clamp(0.04, 1.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 30,
          child: Text('$count',
              textAlign: TextAlign.right,
              style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: Canaan.ink)),
        ),
      ],
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/auth_service.dart';
import '../../services/complaint_service.dart';
import '../../services/session_service.dart';
import '../../services/language_service.dart';
import '../../services/password_reset_service.dart';
import '../../services/notification_service.dart';
import '../../widgets/admin_premium.dart';
import '../../widgets/animations.dart';

/// Admin → Authentication → Password Reset Requests. Cards (never a
/// plain table), summary counts, filters, search and realtime
/// updates. Passwords are never displayed.
class PasswordResetRequestsPage extends StatefulWidget {
  final String adminName;
  const PasswordResetRequestsPage({super.key, this.adminName = ''});

  @override
  State<PasswordResetRequestsPage> createState() =>
      _PasswordResetRequestsPageState();
}

class _PasswordResetRequestsPageState
    extends State<PasswordResetRequestsPage> {
  final _client = Supabase.instance.client;
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> _requests = [];
  bool _isLoading = true;
  String? _loadError;
  String _filter = 'all';
  String _search = '';
  bool _busyAction = false;
  StreamSubscription? _realtimeSub;

  static const _filters = [
    ('all', 'All'),
    ('pending', 'Pending'),
    ('link_sent', 'Link Sent'),
    ('completed', 'Completed'),
    ('rejected', 'Rejected'),
  ];

  @override
  void initState() {
    super.initState();
    _fetchRequests();
    _subscribeRealtime();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _realtimeSub?.cancel();
    super.dispose();
  }

  void _subscribeRealtime() {
    try {
      _realtimeSub = _client
          .from(PasswordResetService.table)
          .stream(primaryKey: ['id'])
          .listen((_) {
        if (mounted) _fetchRequests(silent: true);
      });
    } catch (_) {}
  }

  int _count(String status) =>
      _requests.where((r) => (r['status'] ?? '') == status).length;

  List<Map<String, dynamic>> get _visible {
    final q = _search.trim().toLowerCase();
    return _requests.where((r) {
      if (_filter != 'all' && (r['status'] ?? '') != _filter) return false;
      if (q.isEmpty) return true;
      final name = (r['full_name'] ?? '').toString().toLowerCase();
      final role = PasswordResetService.prettyRole(r['role']?.toString())
          .toLowerCase();
      final date = PasswordResetService.prettyDate(
              r['created_at']?.toString())
          .toLowerCase();
      return name.contains(q) || role.contains(q) || date.contains(q);
    }).toList();
  }

  Future<void> _fetchRequests({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }
    try {
      final rows = await _client
          .from(PasswordResetService.table)
          .select('*')
          .order('created_at', ascending: false);
      if (mounted) {
        setState(() {
          _requests = List<Map<String, dynamic>>.from(rows);
          _isLoading = false;
          _loadError = null;
        });
      }
    } catch (e) {
      if (mounted) {
        if (e.toString().contains('password_reset_requests') ||
            e.toString().contains('PGRST205')) {
          setState(() {
            _isLoading = false;
            _loadError =
                'TABLE_MISSING: ask the developer for the one-time setup, then pull to refresh.';
          });
        } else {
          setState(() {
            _isLoading = false;
            _loadError =
                'Could not load requests. Check your connection and try again. ($e)';
          });
        }
      }
    }
  }

  void _snack(String message, Color color) {
    adminSnack(context, message, color);
  }

  Future<String> _adminLabel() async {
    if (widget.adminName.isNotEmpty) return widget.adminName;
    try {
      final session = await SessionService.getSession();
      if (session != null && session.role == UserRole.admin.name) {
        final profile = await AuthService().getUserById(
            userId: session.userId, role: UserRole.admin);
        final name = (profile?['full_name'] ?? '').toString().trim();
        if (name.isNotEmpty) return name;
      }
    } catch (_) {}
    return 'Admin';
  }

  /// Matches the request to a teacher/student account by full name.
  /// Selects contact info only — the password column is never read.
  /// For students with no personal phone, falls back to a guardian phone.
  Future<Map<String, dynamic>?> _matchAccount(
      Map<String, dynamic> req) async {
    final role = (req['role'] ?? '').toString();
    final table =
        role == PasswordResetService.roleTeacher ? 'teachers' : 'students';
    final hintId = (req['user_id'] ?? '').toString();
    Future<Map<String, dynamic>?> byId(String id) async {
      try {
        final row = await _client
            .from(table)
            .select('id, full_name, username, phone, email, section')
            .eq('id', id)
            .maybeSingle();
        if (row != null) return Map<String, dynamic>.from(row);
      } catch (_) {}
      return null;
    }

    Map<String, dynamic>? account;
    if (hintId.isNotEmpty) account = await byId(hintId);
    if (account == null) {
      try {
        final rows = await _client
            .from(table)
            .select('id, full_name, username, phone, email, section')
            .limit(300);
        final want = PasswordResetService.norm(req['full_name']?.toString());
        for (final r in (rows as List)) {
          final m = Map<String, dynamic>.from(r as Map);
          if (PasswordResetService.norm(m['full_name']?.toString()) == want) {
            account = m;
            break;
          }
        }
      } catch (_) {}
    }
    // Student with no own phone → use a guardian phone as backup contact.
    if (account != null &&
        role != PasswordResetService.roleTeacher &&
        (account['phone'] ?? '').toString().trim().isEmpty) {
      try {
        final row = await _client
            .from(table)
            .select('guardian_phone, father_phone, mother_phone')
            .eq('id', (account['id'] ?? '').toString())
            .maybeSingle();
        if (row != null) {
          final m = Map<String, dynamic>.from(row);
          for (final k in ['guardian_phone', 'father_phone', 'mother_phone']) {
            final p = (m[k] ?? '').toString().trim();
            if (p.isNotEmpty) {
              account['phone'] = p;
              break;
            }
          }
        }
      } catch (_) {}
    }
    return account;
  }

  void _viewRequest(Map<String, dynamic> req) async {
    _snack('Looking up the matching account…', Canaan.royal);
    final account = await _matchAccount(req);
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    _detailSheet(req, account);
  }

  void _detailSheet(
      Map<String, dynamic> req, Map<String, dynamic>? account) {
    final id = (req['id'] as num?)?.toInt();
    final status = (req['status'] ?? '').toString();
    final contact = [
      if ((account?['phone'] ?? '').toString().isNotEmpty)
        '📱 ${(account!['phone'])}',
      if ((account?['email'] ?? '').toString().isNotEmpty)
        '✉️ ${(account!['email'])}',
    ].join('\n');
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (ctx, controller) => Container(
          decoration: const BoxDecoration(
            color: Canaan.card,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SingleChildScrollView(
          controller: controller,
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                        color: Canaan.border,
                        borderRadius: BorderRadius.circular(2))),
              ),
              const SizedBox(height: 20),
              Text(tr('cred_request_title'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Canaan.title(19)),
              const SizedBox(height: 4),
              Text(
                  PasswordResetService.prettyDate(
                      req['created_at']?.toString()),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Canaan.meta(13)),
              const SizedBox(height: 16),
              _infoGrid([
                (tr('cmp_full_name'), (req['full_name'] ?? '').toString()),
                (tr('cmp_role'), PasswordResetService.prettyRole(req['role']?.toString())),
                ('Requested',
                    PasswordResetService.prettyType(req['request_type']?.toString())),
                (tr('c_status'), PasswordResetService.prettyStatus(status)),
              ]),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Canaan.border),
                ),
                child: account == null
                    ? Text(
                        '⚠️ No matching account found by full name. Verify the person manually before approving.',
                        style: Canaan.text(13, color: Canaan.amberDark))
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Matched account ✅',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Canaan.semi(13, color: Canaan.teal)),
                          const SizedBox(height: 6),
                          Text(
                              '${(account['full_name'] ?? '').toString()} • ${(account['section'] ?? '').toString()}\nUsername: ${(account['username'] ?? '').toString()}${contact.isEmpty ? '' : '\n$contact'}',
                              style: Canaan.text(13.5, color: Canaan.ink)),
                          const SizedBox(height: 6),
                          Text(
                              'Passwords are never displayed — only updated through the secure recovery flow.',
                              style: Canaan.meta(12)),
                        ],
                      ),
              ),
              if (status == PasswordResetService.statusCompleted) ...[
                const SizedBox(height: 12),
                Text(
                    '${(req['full_name'] ?? 'The user')} has successfully completed the account recovery process.'
                        .replaceFirst('The user',
                            (req['full_name'] ?? 'The user').toString()),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: Canaan.semi(13, color: Canaan.teal)),
              ],
              const SizedBox(height: 20),
              if (status == PasswordResetService.statusPending) ...[
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    SizedBox(
                      width: (MediaQuery.of(ctx).size.width - 58) / 2,
                      child: AdminPrimaryButton(
                        label: tr('cred_approve_request'),
                        onPressed: _busyAction || id == null
                            ? null
                            : () {
                                Navigator.pop(ctx);
                                _approveRequest(req, account);
                              },
                        loading: false,
                        color: Canaan.teal,
                        icon: Icons.check_circle_rounded,
                      ),
                    ),
                    SizedBox(
                      width: (MediaQuery.of(ctx).size.width - 58) / 2,
                      child: AdminPrimaryButton(
                        label: tr('c_reject'),
                        onPressed: _busyAction || id == null
                            ? null
                            : () {
                                Navigator.pop(ctx);
                                _setStatus(req, PasswordResetService.statusRejected);
                              },
                        loading: false,
                        color: Canaan.danger,
                      ),
                    ),
                  ],
                ),
              ] else
                AdminOutlineButton(
                  label: tr('c_close'),
                  onPressed: () => Navigator.pop(ctx),
                  color: Canaan.royal,
                ),
              const SizedBox(height: 12),
            ],
          ),
        ),
        ),
      ),
    );
  }

  Future<void> _setStatus(Map<String, dynamic> req, String status) async {
    final id = (req['id'] as num?)?.toInt();
    if (id == null || _busyAction) return;
    setState(() => _busyAction = true);
    try {
      final admin = await _adminLabel();
      final now = DateTime.now().toIso8601String();
      await _client.from(PasswordResetService.table).update({
        'status': status,
        'processed_by': admin,
        'processed_at': now,
        'updated_at': now,
      }).eq('id', id);
      // 🔔 Notify the user of the rejection (fire-and-forget).
      if (status == PasswordResetService.statusRejected) {
        try {
          final targetUserId = (req['user_id'] ?? '').toString();
          if (targetUserId.isNotEmpty) {
            NotificationService.passwordResetDecided(
              requestId: id.toString(),
              userId: targetUserId,
              approved: false,
            );
          }
        } catch (_) {}
      }
      _snack(
          status == PasswordResetService.statusRejected
              ? tr('cred_request_rejected')
              : 'Request updated.',
          status == PasswordResetService.statusRejected
              ? Canaan.danger
              : Canaan.teal);
      await _fetchRequests(silent: true);
    } catch (e) {
      _snack('Could not update. Please try again. ($e)', Canaan.danger);
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  /// Approves the request so the person can continue straight into
  /// account recovery in the app. Records the admin + timestamp and
  /// opens a 30-minute approval window. No codes, no SMS.
  Future<void> _approveRequest(
      Map<String, dynamic> req, Map<String, dynamic>? account) async {
    final id = (req['id'] as num?)?.toInt();
    if (id == null || _busyAction) return;
    if (account == null) {
      _snack(
          'No matching account found. Verify the person before approving.',
          Canaan.warning);
      return;
    }
    setState(() => _busyAction = true);
    try {
      final admin = await _adminLabel();
      final now = DateTime.now();
      await _client.from(PasswordResetService.table).update({
        'status': PasswordResetService.statusLinkSent,
        'token_expires_at':
            now.add(const Duration(minutes: PasswordResetService.tokenValidityMinutes)).toIso8601String(),
        'attempts': 0,
        'user_id': (account['id'] ?? '').toString(),
        'processed_by': admin,
        'processed_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      }).eq('id', id);
      await _fetchRequests(silent: true);
      // 🔔 Notify the user of the approval (fire-and-forget).
      try {
        final targetUserId = (account['id'] ?? '').toString();
        if (targetUserId.isNotEmpty) {
          NotificationService.passwordResetDecided(
            requestId: id.toString(),
            userId: targetUserId,
            approved: true,
          );
        }
      } catch (_) {}
      _snack(tr('cred_request_approved'),
          Canaan.teal);
    } catch (e) {
      _snack('Could not approve. Please try again. ($e)', Canaan.danger);
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LangBuilder(
      builder: (_) => Scaffold(
        backgroundColor: Canaan.bg,
        appBar: adminAppBar(tr('cred_change_credentials')),
        body: RefreshIndicator(
          onRefresh: () => _fetchRequests(),
          color: Canaan.royal,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AdminHeader(
                  icon: Icons.lock_person_rounded,
                  title: 'Authentication',
                  subtitle:
                      'Review account recovery requests from students and teachers.',
                  accent: Canaan.royal,
                ),
                const SizedBox(height: 12),
                _summaryGrid(),
                const SizedBox(height: 16),
                SectionTitle(
                  tr('cred_change_credentials'),
                  accent: Canaan.royal,
                ),
                const SizedBox(height: 10),
                AdminSearchBar(
                  controller: _searchController,
                  hint: '🔍 Search by name, role, date...',
                  onChanged: (v) => setState(() => _search = v),
                  onClear: () {
                    _searchController.clear();
                    setState(() => _search = '');
                  },
                ),
                const SizedBox(height: 10),
                _filterChips(),
                const SizedBox(height: 12),
                _requestList(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _summaryGrid() {
    final cards = [
      _miniStat(tr('c_pending') ?? 'Pending', '${_count(PasswordResetService.statusPending)}',
          Icons.hourglass_top_rounded, Canaan.warning),
      _miniStat('Link Sent', '${_count(PasswordResetService.statusLinkSent)}',
          Icons.send_rounded, Canaan.royal),
      _miniStat('Completed', '${_count(PasswordResetService.statusCompleted)}',
          Icons.verified_rounded, Canaan.teal),
      _miniStat('Total Requests', '${_requests.length}',
          Icons.folder_rounded, Canaan.purple),
    ];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 112,
      ),
      itemCount: cards.length,
      itemBuilder: (_, i) => cards[i],
    );
  }

  Widget _miniStat(String label, String value, IconData icon, Color color) {
    return AdminCard(
      padding: const EdgeInsets.all(14),
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 20),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Canaan.title(24)),
            const SizedBox(width: 8),
            Flexible(
              child: Text(label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Canaan.meta(11.5)),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _filterChips() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (value, label) in _filters)
          ChoiceChip(
            label: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Canaan.semi(12.5,
                    color: _filter == value ? Colors.white : Canaan.body)),
            selected: _filter == value,
            onSelected: (_) => setState(() => _filter = value),
            selectedColor: Canaan.royal,
            backgroundColor: Canaan.card,
            side: const BorderSide(color: Canaan.border),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20)),
            showCheckmark: false,
          ),
      ],
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case PasswordResetService.statusPending:
        return Canaan.warning;
      case PasswordResetService.statusLinkSent:
        return Canaan.royal;
      case PasswordResetService.statusCompleted:
        return Canaan.teal;
      default:
        return Canaan.danger;
    }
  }

  Widget _requestList() {
    if (_isLoading) {
      return const AdminLoading(topPadding: 40);
    }
    if (_loadError != null) {
      final missing = _loadError!.startsWith('TABLE_MISSING');
      return AdminErrorState(
        message: missing
            ? 'The password_reset_requests table does not exist yet. Run the one-time setup SQL in Supabase, then pull to refresh.'
            : _loadError!,
        onRetry: () => _fetchRequests(),
      );
    }
    final items = _visible;
    if (items.isEmpty) {
      return const AdminEmpty(
        icon: Icons.mark_email_read_outlined,
        title: 'No reset requests found.',
      );
    }
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _requestCard(items[i]),
    );
  }

  Widget _requestCard(Map<String, dynamic> r) {
    final status = (r['status'] ?? '').toString();
    final color = _statusColor(status);
    final name = (r['full_name'] ?? '').toString();
    return AdminCard(
      padding: const EdgeInsets.all(16),
      radius: 16,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Canaan.title(16)),
          ),
          const SizedBox(width: 8),
          StatusPill(text: PasswordResetService.prettyStatus(status), color: color),
        ]),
        const SizedBox(height: 6),
        Text(
            '${PasswordResetService.prettyRole(r['role']?.toString())} • ${PasswordResetService.prettyType(r['request_type']?.toString())} • ${PasswordResetService.prettyDate(r['created_at']?.toString())}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Canaan.text(13, color: Canaan.muted)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            MiniAction(
              label: tr('c_view_details'),
              icon: Icons.visibility_rounded,
              color: Canaan.royal,
              onTap: () => _viewRequest(r),
            ),
          ],
        ),
      ]),
    );
  }

  Widget _infoGrid(List<(String, String)> rows) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 74,
      ),
      itemCount: rows.length,
      itemBuilder: (_, i) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Canaan.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(rows[i].$1,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Canaan.text(11.5, color: Canaan.muted)),
            const SizedBox(height: 2),
            Text(rows[i].$2,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Canaan.semi(14, color: Canaan.ink)),
          ],
        ),
      ),
    );
  }
}

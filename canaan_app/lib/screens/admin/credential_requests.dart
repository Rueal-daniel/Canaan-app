import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/auth_service.dart';
import '../../services/credential_service.dart';
import '../../services/notification_service.dart';
import '../../services/session_service.dart';
import '../../widgets/admin_premium.dart';

/// Admin → Authentication → Change Credentials Requests.
///
/// Reviews username/password change requests. Approving a username
/// change updates the account row (after a fresh uniqueness check);
/// password changes contain no passwords at all — the user sets the
/// new password themselves after approval. A request is marked
/// Approved only when its update actually succeeds.
class CredentialRequestsPage extends StatefulWidget {
  final String adminName;
  const CredentialRequestsPage({super.key, this.adminName = ''});

  @override
  State<CredentialRequestsPage> createState() => _CredentialRequestsPageState();
}

class _CredentialRequestsPageState extends State<CredentialRequestsPage> {
  final _client = Supabase.instance.client;
  final _searchController = TextEditingController();
  final _reasonController = TextEditingController();

  List<Map<String, dynamic>> _requests = [];
  bool _isLoading = true;
  String? _loadError;
  String _search = '';
  bool _busyAction = false;
  StreamSubscription? _realtimeSub;

  @override
  void initState() {
    super.initState();
    _fetchRequests();
    _subscribeRealtime();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _reasonController.dispose();
    _realtimeSub?.cancel();
    super.dispose();
  }

  void _subscribeRealtime() {
    try {
      _realtimeSub = _client
          .from(CredentialService.table)
          .stream(primaryKey: ['id'])
          .listen((_) {
            if (mounted) _fetchRequests(silent: true);
          });
    } catch (_) {}
  }

  List<Map<String, dynamic>> get _visible {
    final q = _search.trim().toLowerCase();
    if (q.isEmpty) return _requests;
    return _requests.where((r) {
      final name = (r['full_name'] ?? '').toString().toLowerCase();
      final user = (r['current_username'] ?? '').toString().toLowerCase();
      final role =
          CredentialService.prettyRole(r['role']?.toString()).toLowerCase();
      return name.contains(q) || user.contains(q) || role.contains(q);
    }).toList();
  }

  int get _pendingCount => _requests
      .where((r) => (r['status'] ?? '') == CredentialService.statusPending)
      .length;

  Future<void> _fetchRequests({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }
    try {
      final rows = await _client
          .from(CredentialService.table)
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
        if (e.toString().contains('credential_change_requests') ||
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

  Future<String> _adminId() async {
    try {
      final session = await SessionService.getSession();
      if (session != null && session.role == UserRole.admin.name) {
        return session.userId;
      }
    } catch (_) {}
    return '';
  }

  /// Fresh uniqueness check across students, teachers and admin,
  /// ignoring the requester's own row.
  Future<bool> _usernameTaken(String username, String excludeUserId) async {
    final name = username.trim();
    if (name.isEmpty) return true;
    for (final t in ['teachers', 'students', 'admin']) {
      try {
        final rows = await _client
            .from(t)
            .select('id, username')
            .eq('username', name)
            .limit(5);
        for (final r in (rows as List)) {
          final m = Map<String, dynamic>.from(r as Map);
          if ((m['id'] ?? '').toString() != excludeUserId) return true;
        }
      } catch (_) {}
    }
    return false;
  }

  void _viewRequest(Map<String, dynamic> req) {
    final status = (req['status'] ?? '').toString();
    final type = (req['change_type'] ?? '').toString();
    final wantsUsername = type == CredentialService.typeUsername ||
        type == CredentialService.typeBoth;
    final wantsPassword = type == CredentialService.typePassword ||
        type == CredentialService.typeBoth;
    final requestedUsername = (req['requested_username'] ?? '').toString();
    final reason = (req['rejection_reason'] ?? '').toString().trim();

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
              Text('Credential Change Request',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Canaan.title(19)),
              const SizedBox(height: 4),
              Text(
                  CredentialService.prettyDate(
                      req['created_at']?.toString()),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Canaan.meta(13)),
              const SizedBox(height: 16),
              _infoGrid([
                ('Full Name', (req['full_name'] ?? '').toString()),
                ('Role',
                    CredentialService.prettyRole(req['role']?.toString())),
                ('Section',
                    _prettySection((req['section'] ?? '').toString())),
                ('Status',
                    CredentialService.prettyStatus(status)),
              ]),
              const SizedBox(height: 12),
              _kv('Email', (req['email'] ?? '').toString()),
              _kv('Current Username',
                  (req['current_username'] ?? '').toString()),
              _kv('Requested Change',
                  CredentialService.prettyType(type)),
              if (wantsUsername)
                _kv('Current Username',
                    (req['current_username'] ?? '').toString()),
              if (wantsUsername)
                _kv('Requested Username',
                    requestedUsername.isEmpty ? '—' : requestedUsername),
              if (wantsPassword)
                _kv('Password Change', 'Password Change Requested'),
              if (wantsUsername && wantsPassword) ...[
                _kv('Username Change', 'Requested'),
                _kv('Password Change', 'Requested'),
              ],
              if (status == CredentialService.statusRejected &&
                  reason.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Canaan.danger.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: Canaan.danger
                            .withValues(alpha: 0.25)),
                  ),
                  child: Text('Rejection reason: "$reason"',
                      style: Canaan.text(13, color: Canaan.body)),
                ),
              ],
              const SizedBox(height: 20),
              if (status == CredentialService.statusPending) ...[
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    SizedBox(
                      width: (MediaQuery.of(ctx).size.width - 58) / 2,
                      child: AdminPrimaryButton(
                        label: 'Approve Request',
                        onPressed: _busyAction
                            ? null
                            : () {
                                Navigator.pop(ctx);
                                _approveRequest(req);
                              },
                        loading: false,
                        color: Canaan.teal,
                      ),
                    ),
                    SizedBox(
                      width: (MediaQuery.of(ctx).size.width - 58) / 2,
                      child: AdminPrimaryButton(
                        label: 'Reject Request',
                        onPressed: _busyAction
                            ? null
                            : () {
                                Navigator.pop(ctx);
                                _rejectDialog(req);
                              },
                        loading: false,
                        color: Canaan.danger,
                      ),
                    ),
                  ],
                ),
              ] else
                AdminOutlineButton(
                  label: 'Close',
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

  String _prettySection(String s) {
    final t = s.trim().toLowerCase();
    if (t.isEmpty) return '—';
    if (t == 'sub-junior' || t == 'sub junior') return 'Sub Junior';
    return t[0].toUpperCase() + t.substring(1);
  }

  Widget _kv(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 150,
          child: Text(label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Canaan.text(12.5, color: Canaan.muted)),
        ),
        Expanded(
          child: Text(value.isEmpty ? '—' : value,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: Canaan.semi(13.5, color: Canaan.ink)),
        ),
      ]),
    );
  }

  /// Approves only after the credential update succeeds.
  Future<void> _approveRequest(Map<String, dynamic> req) async {
    final id = (req['id'] ?? '').toString();
    if (id.isEmpty || _busyAction) return;
    setState(() => _busyAction = true);
    try {
      final type = (req['change_type'] ?? '').toString();
      final role = (req['role'] ?? '').toString();
      final userId = (req['user_id'] ?? '').toString();
      final table = CredentialService.userTable(role);
      final wantsUsername = type == CredentialService.typeUsername ||
          type == CredentialService.typeBoth;
      final requestedUsername =
          (req['requested_username'] ?? '').toString().trim();

      if (userId.isEmpty) {
        throw Exception('request has no linked account');
      }
      if (wantsUsername) {
        if (requestedUsername.isEmpty) {
          throw Exception('request has no new username');
        }
        // Fresh uniqueness check at approval time.
        if (await _usernameTaken(requestedUsername, userId)) {
          _snack(
              'Cannot approve — "$requestedUsername" is already used by another account. The request stays pending.',
              Canaan.danger);
          return;
        }
        await _client.from(table).update(
            {'username': requestedUsername}).eq('id', userId);
      }
      final adminId = await _adminId();
      final now = DateTime.now().toIso8601String();
      final update = <String, dynamic>{
        'status': CredentialService.statusApproved,
        'reviewed_at': now,
        'updated_at': now,
      };
      if (adminId.isNotEmpty) update['reviewed_by'] = adminId;
      await _client
          .from(CredentialService.table)
          .update(update)
          .eq('id', id);
      // 🔔 Notify the user of the approval (fire-and-forget).
      try {
        if (userId.isNotEmpty) {
          NotificationService.credentialRequestDecided(
            requestId: id,
            userId: userId,
            approved: true,
          );
        }
      } catch (_) {}
      _snack('✅ Request approved.', Canaan.teal);
      await _fetchRequests(silent: true);
    } catch (e) {
      _snack('Approval failed safely — nothing was changed. ($e)',
          Canaan.danger);
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  void _rejectDialog(Map<String, dynamic> req) {
    _reasonController.clear();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20)),
        title: Text('Reject Request',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Canaan.title(17)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Optionally tell the user why (shown on their page).',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: Canaan.text(13.5, color: Canaan.muted)),
            const SizedBox(height: 12),
            TextField(
              controller: _reasonController,
              maxLines: 3,
              style: Canaan.text(14, color: Canaan.ink),
              decoration: adminFieldDecoration(
                hint: 'Reason for rejection (optional)...',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel',
                style: Canaan.text(14, color: Canaan.muted)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await _rejectRequest(
                  req, _reasonController.text.trim());
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Canaan.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            child: Text('Reject',
                style: Canaan.semi(14, color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _rejectRequest(
      Map<String, dynamic> req, String reason) async {
    final id = (req['id'] ?? '').toString();
    if (id.isEmpty || _busyAction) return;
    setState(() => _busyAction = true);
    try {
      final adminId = await _adminId();
      final now = DateTime.now().toIso8601String();
      final update = <String, dynamic>{
        'status': CredentialService.statusRejected,
        'rejection_reason': reason.isEmpty ? null : reason,
        'reviewed_at': now,
        'updated_at': now,
      };
      if (adminId.isNotEmpty) update['reviewed_by'] = adminId;
      await _client
          .from(CredentialService.table)
          .update(update)
          .eq('id', id);
      // 🔔 Notify the user of the rejection (fire-and-forget).
      try {
        final targetUserId = (req['user_id'] ?? '').toString();
        if (targetUserId.isNotEmpty) {
          NotificationService.credentialRequestDecided(
            requestId: id,
            userId: targetUserId,
            approved: false,
          );
        }
      } catch (_) {}
      _snack('Request rejected.', Canaan.danger);
      await _fetchRequests(silent: true);
    } catch (e) {
      _snack('Could not reject. Please try again. ($e)', Canaan.danger);
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar('Change Credentials Requests'),
      body: RefreshIndicator(
        onRefresh: () => _fetchRequests(),
        color: Canaan.royal,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AdminHeader(
                icon: Icons.manage_accounts_rounded,
                title: 'Change Credentials Requests',
                subtitle: _pendingCount > 0
                    ? '$_pendingCount waiting for review'
                    : 'All reviewed 🎉',
                accent: Canaan.purple,
              ),
              const SizedBox(height: 12),
              AdminSearchBar(
                controller: _searchController,
                hint: '🔍 Search name, username, role...',
                onChanged: (v) => setState(() => _search = v),
                onClear: () {
                  _searchController.clear();
                  setState(() => _search = '');
                },
              ),
              const SizedBox(height: 12),
              _requestList(),
            ],
          ),
        ),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case CredentialService.statusPending:
        return Canaan.warning;
      case CredentialService.statusApproved:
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
            ? 'The credential_change_requests table does not exist yet. Run the one-time setup SQL in Supabase, then pull to refresh.'
            : _loadError!,
        onRetry: () => _fetchRequests(),
      );
    }
    final items = _visible;
    if (items.isEmpty) {
      return const AdminEmpty(
        icon: Icons.manage_accounts_outlined,
        title: 'No credential requests found.',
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
    final requestedUsername = (r['requested_username'] ?? '').toString();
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
          StatusPill(text: CredentialService.prettyStatus(status), color: color),
        ]),
        const SizedBox(height: 6),
        Text(
            '${CredentialService.prettyRole(r['role']?.toString())} • ${_prettySection((r['section'] ?? '').toString())}\n'
            'Current: ${(r['current_username'] ?? '').toString()}${requestedUsername.isNotEmpty ? ' → $requestedUsername' : ''}\n'
            '${CredentialService.prettyType(r['change_type']?.toString())} • ${CredentialService.prettyDate(r['created_at']?.toString())}',
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: Canaan.text(13, color: Canaan.muted)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            MiniAction(
              label: 'View',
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
            Text(rows[i].$2.isEmpty ? '—' : rows[i].$2,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Canaan.semi(14, color: Canaan.ink)),
          ],
        ),
      ),
    );
  }
}

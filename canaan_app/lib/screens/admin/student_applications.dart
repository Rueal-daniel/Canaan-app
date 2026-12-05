import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/leave_service.dart';
import '../../widgets/admin_premium.dart';
import '../../widgets/animations.dart';

/// Admin → Students → Student Application.
///
/// Only applications Admin approved AND sent to teachers, grouped
/// Sub Junior → Junior → Senior.
class AdminStudentApplicationsPage extends StatefulWidget {
  const AdminStudentApplicationsPage({super.key});

  @override
  State<AdminStudentApplicationsPage> createState() =>
      _AdminStudentApplicationsPageState();
}

class _AdminStudentApplicationsPageState
    extends State<AdminStudentApplicationsPage> {
  final _client = Supabase.instance.client;

  static const _sections = ['sub-junior', 'junior', 'senior'];

  List<Map<String, dynamic>> _all = [];
  bool _isLoading = true;
  String? _loadError;
  StreamSubscription? _realtimeSub;

  @override
  void initState() {
    super.initState();
    _fetchAll();
    try {
      _realtimeSub = _client
          .from(LeaveService.table)
          .stream(primaryKey: ['id'])
          .listen((_) {
            if (mounted) _fetchAll(silent: true);
          });
    } catch (_) {}
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    super.dispose();
  }

  Future<void> _fetchAll({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }
    try {
      final rows = await _client
          .from(LeaveService.table)
          .select('*')
          .eq('sent_to_teacher', true)
          .order('sent_to_teacher_at', ascending: false);
      if (mounted) {
        setState(() {
          _all = List<Map<String, dynamic>>.from(rows);
          _isLoading = false;
          _loadError = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadError =
              'Could not load applications. Check your connection. ($e)';
        });
      }
    }
  }

  List<Map<String, dynamic>> _forSection(String section) => _all
      .where((m) =>
          LeaveService.normalizeSection(m['section']?.toString()) ==
          section)
      .toList();

  void _viewApplication(Map<String, dynamic> m) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.5,
        maxChildSize: 0.92,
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
              Text('📨 ${(m['student_name'] ?? '').toString()} — Leave Application',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: Canaan.title(18)),
              const SizedBox(height: 12),
              _kv('Section',
                  LeaveService.prettySection(m['section']?.toString())),
              _kv('Application Date',
                  LeaveService.prettyDate(m['application_date']?.toString())),
              _kv('From Date',
                  LeaveService.prettyDate(m['from_date']?.toString())),
              _kv('Status',
                  LeaveService.prettyStatus(m['status']?.toString())),
              _kv('Sent to Teacher',
                  LeaveService.prettyDate(
                      m['sent_to_teacher_at']?.toString())),
              const SizedBox(height: 12),
              Text('Description',
                  style: Canaan.semi(13, color: Canaan.muted)),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Canaan.border),
                ),
                child: Text((m['description'] ?? '').toString(),
                    style: Canaan.text(14, color: Canaan.ink)),
              ),
              if ((m['admin_comment'] ?? '').toString().trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('Admin Comment',
                    style: Canaan.semi(13, color: Canaan.muted)),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Canaan.teal.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Canaan.border),
                  ),
                  child: Text((m['admin_comment'] ?? '').toString(),
                      style: Canaan.text(13.5, color: Canaan.ink)),
                ),
              ],
              const SizedBox(height: 20),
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

  Widget _kv(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 140,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar('Student Application'),
      body: RefreshIndicator(
        onRefresh: () => _fetchAll(),
        color: Canaan.royal,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AdminHeader(
                icon: Icons.send_rounded,
                title: 'Student Application',
                subtitle: 'Approved & sent to teachers',
                accent: Canaan.royal,
              ),
              const SizedBox(height: 16),
              if (_isLoading)
                const AdminLoading(topPadding: 60)
              else if (_loadError != null)
                AdminErrorState(
                  message: _loadError!,
                  onRetry: () => _fetchAll(),
                )
              else
                for (final s in _sections) ...[
                  _sectionBlock(s),
                  const SizedBox(height: 16),
                ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionBlock(String section) {
    final items = _forSection(section);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionTitle(
        LeaveService.prettySection(section),
        accent: Canaan.royal,
        trailing: Text('${items.length}',
            style: Canaan.meta(13)),
      ),
      const SizedBox(height: 10),
      if (items.isEmpty)
        AdminCard(
          padding:
              const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          child: Text('Nothing sent yet.',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Canaan.text(13, color: Canaan.muted)),
        )
      else
        for (final m in items) ...[
          FadeInSlide(
            index: 0,
            child: AdminCard(
              onTap: () => _viewApplication(m),
              padding: const EdgeInsets.all(16),
              radius: 16,
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: Canaan.teal.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.send_rounded,
                      size: 20, color: Canaan.teal),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            '${(m['student_name'] ?? '').toString()} — Leave Application',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Canaan.semi(14.5, color: Canaan.ink)),
                        const SizedBox(height: 2),
                        Text(
                            'From: ${LeaveService.prettyDate(m['from_date']?.toString())}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Canaan.meta(12.5)),
                      ]),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_ios_rounded,
                    size: 16, color: Canaan.muted),
              ]),
            ),
          ),
          const SizedBox(height: 8),
        ],
    ]);
  }
}

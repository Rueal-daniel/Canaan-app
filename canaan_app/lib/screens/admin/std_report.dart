import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/attendance_report_service.dart';
import '../../services/session_service.dart';
import '../../widgets/admin_premium.dart';

/// Admin → Students → Student Attendance Reports.
///
/// Reviews attendance reports sent by teachers: view details,
/// approve, or reject with a mandatory reason.
class StdReport extends StatefulWidget {
  const StdReport({super.key});

  @override
  State<StdReport> createState() => _StdReportState();
}

class _StdReportState extends State<StdReport> {
  final _client = Supabase.instance.client;

  bool _isLoading = true;
  List<Map<String, dynamic>> _reports = [];
  String _filter = 'all'; // all|pending|approved|rejected

  int _count(String status) => _reports
      .where((r) =>
          AttendanceReportService.norm(r['status']?.toString()) == status)
      .length;

  List<Map<String, dynamic>> get _filtered {
    if (_filter == 'all') return _reports;
    return _reports
        .where((r) =>
            AttendanceReportService.norm(r['status']?.toString()) == _filter)
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() => _isLoading = true);
    try {
      // select('*') so new review columns work with or without migration.
      final rows = await _client
          .from('attendance_reports')
          .select('*')
          .order('date', ascending: false);
      if (mounted) {
        setState(() {
          _reports = List<Map<String, dynamic>>.from(rows);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        adminSnack(context, 'Could not load reports.', Canaan.danger);
      }
    }
  }

  Future<String> _adminId() async {
    try {
      final session = await SessionService.getSession();
      if (session != null && session.role == 'admin') return session.userId;
    } catch (_) {}
    return '';
  }

  String _prettySection(String? section) {
    final s = (section ?? '').trim();
    if (s == 'sub-junior') return 'Sub Junior';
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }

  String _prettyDate(String raw) {
    try {
      final d = DateTime.parse(raw);
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];
      const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      return '${weekdays[d.weekday - 1]}, ${months[d.month - 1]} ${d.day}, ${d.year}';
    } catch (_) {
      return raw;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar('Student Attendance Reports'),
      body: _isLoading
          ? const AdminLoading()
          : RefreshIndicator(
              onRefresh: _fetch,
              color: Canaan.royal,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const AdminHeader(
                      icon: Icons.fact_check_rounded,
                      title: 'Student Attendance Reports',
                      subtitle: 'Review reports sent by teachers.',
                      accent: Canaan.royal,
                    ),
                    const SizedBox(height: 14),
                    _summaryGrid(),
                    const SizedBox(height: 16),
                    _filterChips(),
                    const SizedBox(height: 12),
                    _reportList(),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _summaryGrid() {
    final cards = [
      StatCard(
          label: 'Pending Reports',
          value: '${_count(AttendanceReportService.pending)}',
          icon: Icons.hourglass_top_rounded,
          color: Canaan.warning),
      StatCard(
          label: 'Approved Reports',
          value: '${_count(AttendanceReportService.approved)}',
          icon: Icons.verified_rounded,
          color: Canaan.teal),
      StatCard(
          label: 'Rejected Reports',
          value: '${_count(AttendanceReportService.rejected)}',
          icon: Icons.cancel_rounded,
          color: Canaan.danger),
      StatCard(
          label: 'Total Reports',
          value: '${_reports.length}',
          icon: Icons.folder_rounded,
          color: Canaan.violet),
    ];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 132,
      ),
      itemCount: cards.length,
      itemBuilder: (_, i) => cards[i],
    );
  }

  Widget _filterChips() {
    const options = [
      ('all', 'All'),
      ('pending', 'Pending'),
      ('approved', 'Approved'),
      ('rejected', 'Rejected'),
    ];
    return Wrap(
      spacing: 8,
      children: [
        for (final (value, label) in options)
          ChoiceChip(
            label: Text(label, style: GoogleFonts.poppins(fontSize: 12.5, fontWeight: FontWeight.w600)),
            selected: _filter == value,
            onSelected: (_) => setState(() => _filter = value),
            selectedColor: Canaan.navy,
            labelStyle: GoogleFonts.poppins(
                color: _filter == value ? Colors.white : Canaan.body),
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            side: const BorderSide(color: Canaan.border),
          ),
      ],
    );
  }

  Widget _reportList() {
    final items = _filtered;
    if (items.isEmpty) {
      return const AdminEmpty(
        icon: Icons.folder_off_rounded,
        title: 'No reports found.',
      );
    }
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final r = items[i];
        final status = AttendanceReportService.norm(r['status']?.toString());
        final color = AttendanceReportService.color(status);
        return AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(_prettyDate((r['date'] ?? '').toString()),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Canaan.semi(14)),
                  ),
                  StatusPill(
                      text: AttendanceReportService.label(status),
                      color: color),
                ],
              ),
              const SizedBox(height: 6),
              Text('${r['teacher_name'] ?? ''} • ${_prettySection(r['section']?.toString())}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Canaan.meta(12.5)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StatusPill(text: 'Total ${r['total_students'] ?? 0}', color: Canaan.violet),
                  StatusPill(text: 'Present ${r['present_count'] ?? 0}', color: Canaan.teal),
                  StatusPill(text: 'Absent ${r['absent_count'] ?? 0}', color: Canaan.danger),
                  StatusPill(text: 'Late ${r['late_count'] ?? 0}', color: Canaan.warning),
                ],
              ),
              const SizedBox(height: 12),
              AdminOutlineButton(
                label: 'View',
                icon: Icons.visibility_rounded,
                onPressed: () => _viewReport(r),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Detail card/modal with summary, student table and approve/reject.
  void _viewReport(Map<String, dynamic> r) {
    final reportId = (r['id'] as num).toInt();
    final status = AttendanceReportService.norm(r['status']?.toString());
    final color = AttendanceReportService.color(status);
    final students = r['students'] is List ? List.from(r['students']) : [];
    final sectionLabel = _prettySection(r['section']?.toString());
    final reason = r['rejection_reason']?.toString() ?? '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.88,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (ctx, scrollController) => Container(
          decoration: const BoxDecoration(
            color: Canaan.bg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SingleChildScrollView(
            controller: scrollController,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: Canaan.border, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text('Attendance Report',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Canaan.title(20)),
                    ),
                    StatusPill(
                        text: AttendanceReportService.label(status),
                        color: color),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Date: ${_prettyDate((r['date'] ?? '').toString())}',
                    style: Canaan.text(13.5)),
                Text('Teacher: ${r['teacher_name'] ?? ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Canaan.text(13.5)),
                Text('Section: $sectionLabel',
                    style: Canaan.text(13.5)),
                const SizedBox(height: 16),
                AdminCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Summary', style: Canaan.semi(14)),
                      const SizedBox(height: 10),
                      _summaryRow('Total Students', '${r['total_students'] ?? 0}'),
                      _summaryRow('Present', '${r['present_count'] ?? 0}'),
                      _summaryRow('Absent', '${r['absent_count'] ?? 0}'),
                      _summaryRow('Late', '${r['late_count'] ?? 0}'),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SectionTitle('Students (${students.length})'),
                const SizedBox(height: 10),
                AdminCard(
                  padding: EdgeInsets.zero,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Table(
                      columnWidths: const {
                        0: FlexColumnWidth(2),
                        1: FlexColumnWidth(1.2),
                        2: FlexColumnWidth(1),
                      },
                      children: [
                        TableRow(
                          decoration: const BoxDecoration(
                            color: Color(0xFFF8FAFC),
                          ),
                          children: [
                            _cell('Student Name', header: true),
                            _cell('Section', header: true),
                            _cell('Status', header: true),
                          ],
                        ),
                        for (final s in students)
                          TableRow(
                            children: [
                              _cell((s is Map ? s['name'] : '').toString()),
                              _cell(sectionLabel),
                              _cellStatus(s is Map ? s['status']?.toString() : ''),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                if (status == AttendanceReportService.rejected && reason.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Canaan.dangerTint,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Canaan.danger.withValues(alpha: 0.25)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Rejected by Admin',
                            style: Canaan.semi(14, color: Canaan.danger)),
                        const SizedBox(height: 6),
                        Text('Reason: "$reason"',
                            style: Canaan.text(13)),
                      ],
                    ),
                  ),
                ],
                if (status == AttendanceReportService.pending) ...[
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: AdminPrimaryButton(
                          label: 'Approve',
                          icon: Icons.check_rounded,
                          color: Canaan.teal,
                          onPressed: () {
                            Navigator.pop(ctx);
                            _confirmApprove(reportId);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AdminPrimaryButton(
                          label: 'Reject',
                          icon: Icons.close_rounded,
                          color: Canaan.danger,
                          onPressed: () {
                            Navigator.pop(ctx);
                            _rejectDialog(reportId);
                          },
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cell(String text, {bool header = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Text(text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: header ? Canaan.meta(12.5) : Canaan.text(12.5)),
    );
  }

  Widget _cellStatus(String? status) {
    final s = AttendanceReportService.norm(status);
    final color = s == 'present'
        ? Canaan.teal
        : s == 'late'
            ? Canaan.warning
            : Canaan.danger;
    final label = s == 'present' ? 'Present' : s == 'late' ? 'Late' : 'Absent';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: StatusPill(text: label, color: color),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Canaan.meta(13)),
          Text(value, style: Canaan.semi(13)),
        ],
      ),
    );
  }

  void _confirmApprove(int reportId) async {
    final yes = await showAdminConfirm(
      context,
      title: 'Approve Attendance Report?',
      message: 'Are you sure you want to approve this attendance report?',
      confirmLabel: 'Approve Report',
    );
    if (yes != true) return;
    final adminId = await _adminId();
    try {
      await AttendanceReportService.approveReport(_client, reportId, adminId);
      await _fetch();
      if (!mounted) return;
      adminSnack(context, 'Report approved.', Canaan.teal);
    } catch (e) {
      if (!mounted) return;
      adminSnack(context, 'Could not approve. Please try again.', Canaan.danger);
    }
  }

  void _rejectDialog(int reportId) {
    final reasonController = TextEditingController();
    String? error;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: Colors.white,
          title: Text('Reject Attendance Report',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 17)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Please provide a reason for rejecting this attendance report.',
                  style: GoogleFonts.poppins(fontSize: 13.5, color: Canaan.muted)),
              const SizedBox(height: 12),
              TextField(
                controller: reasonController,
                maxLines: 4,
                style: Canaan.text(14),
                decoration: adminFieldDecoration(hint: 'Reason for rejection').copyWith(
                  errorText: error,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: GoogleFonts.poppins(color: Canaan.muted)),
            ),
            ElevatedButton(
              onPressed: () async {
                if (reasonController.text.trim().isEmpty) {
                  setDialogState(() => error = 'Reason is required');
                  return;
                }
                Navigator.pop(ctx);
                final adminId = await _adminId();
                try {
                  await AttendanceReportService.rejectReport(
                      _client, reportId, adminId, reasonController.text.trim());
                  await _fetch();
                  if (!mounted) return;
                  adminSnack(context, 'Report rejected.', Canaan.danger);
                } catch (e) {
                  if (!mounted) return;
                  adminSnack(context, 'Could not reject. Please try again.', Canaan.danger);
                } finally {
                  reasonController.dispose();
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Canaan.danger,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              child: Text('Reject Report', style: GoogleFonts.poppins(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }
}

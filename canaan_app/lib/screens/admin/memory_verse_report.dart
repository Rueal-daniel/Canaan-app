import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/recitation_service.dart';
import '../../services/session_service.dart';
import '../../services/auth_service.dart';
import '../../widgets/admin_premium.dart';

/// Admin → Students → Memory Verse Reports.
///
/// Reviews recitation reports sent by teachers: card-style detail,
/// approve, or reject with a mandatory reason.
class MemoryVerseReports extends StatefulWidget {
  const MemoryVerseReports({super.key});

  @override
  State<MemoryVerseReports> createState() => _MemoryVerseReportsState();
}

class _MemoryVerseReportsState extends State<MemoryVerseReports> {
  final _client = Supabase.instance.client;

  bool _isLoading = true;
  List<Map<String, dynamic>> _reports = [];
  String _filter = 'all'; // all|pending|approved|rejected

  int _count(String status) => _reports
      .where((r) =>
          RecitationService.norm(r['status']?.toString()) == status)
      .length;

  List<Map<String, dynamic>> get _filtered {
    if (_filter == 'all') return _reports;
    return _reports
        .where((r) =>
            RecitationService.norm(r['status']?.toString()) == _filter)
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
      final rows = await _client
          .from('memory_verse_reports')
          .select('*')
          .order('date', ascending: false);
      if (mounted) {
        setState(() {
          _reports = List<Map<String, dynamic>>.from(rows);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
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

  String _prettySection(String? section) {
    final s = (section ?? '').trim();
    if (s == 'sub-junior') return 'Sub Junior';
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }

  void _snack(String message, Color color) {
    adminSnack(context, message, color);
  }

  int _num(Map<String, dynamic> r, String key) =>
      (r[key] as num?)?.toInt() ?? 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar('Memory Verse Reports'),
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
                      icon: Icons.menu_book_rounded,
                      title: 'Memory Verse Reports',
                      subtitle: 'Review recitation reports sent by teachers.',
                      accent: Canaan.violet,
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
          value: '${_count(RecitationService.pending)}',
          icon: Icons.hourglass_top_rounded,
          color: Canaan.warning),
      StatCard(
          label: 'Approved Reports',
          value: '${_count(RecitationService.approved)}',
          icon: Icons.verified_rounded,
          color: Canaan.teal),
      StatCard(
          label: 'Rejected Reports',
          value: '${_count(RecitationService.rejected)}',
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
            label: Text(label,
                style: GoogleFonts.poppins(
                    fontSize: 12.5, fontWeight: FontWeight.w600)),
            selected: _filter == value,
            onSelected: (_) => setState(() => _filter = value),
            selectedColor: Canaan.navy,
            labelStyle: GoogleFonts.poppins(
                color: _filter == value
                    ? Colors.white
                    : Canaan.body),
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20)),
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
        final status = RecitationService.norm(r['status']?.toString());
        final color = RecitationService.color(status);
        final ref = (r['verse_title'] ?? '').toString().trim();
        return AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                        ref.isEmpty ? 'Memory Verse' : ref,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Canaan.semi(15)),
                  ),
                  StatusPill(
                      text: RecitationService.label(status), color: color),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                  '${RecitationService.prettyDate(r['date']?.toString())} • ${r['teacher_name'] ?? ''} • ${_prettySection(r['section']?.toString())}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Canaan.meta(12.5)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StatusPill(
                      text: 'Recited ${_num(r, 'recited_count')}',
                      color: Canaan.teal),
                  StatusPill(
                      text: 'Half ${_num(r, 'half_recited_count')}',
                      color: Canaan.warning),
                  StatusPill(
                      text: 'Not ${_num(r, 'not_recited_count')}',
                      color: Canaan.danger),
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

  void _viewReport(Map<String, dynamic> r) {
    final reportId = (r['id'] as num).toInt();
    final status = RecitationService.norm(r['status']?.toString());
    final color = RecitationService.color(status);
    final students =
        r['student_details'] is List ? List.from(r['student_details']) : [];
    final reason = r['rejection_reason']?.toString() ?? '';
    final ref = (r['verse_title'] ?? '').toString().trim();
    final content = (r['verse_content'] ?? '').toString().trim();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.9,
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
                    decoration: BoxDecoration(
                        color: Canaan.border,
                        borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(
                      child: Text('Memory Verse Recitation Report',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: Canaan.ink)),
                    ),
                    StatusPill(
                        text: RecitationService.label(status),
                        color: color),
                  ],
                ),
                const SizedBox(height: 4),
                Text(RecitationService.prettyDate(r['date']?.toString()),
                    style: Canaan.meta(13.5)),
                const SizedBox(height: 16),
                _infoBoxes(r, status, color),
                const SizedBox(height: 16),
                _recitationSummary(r),
                const SizedBox(height: 16),
                _verseBox(ref.isEmpty ? 'Memory Verse' : ref, content),
                const SizedBox(height: 16),
                SectionTitle('Students (${students.length})'),
                const SizedBox(height: 10),
                _studentCards(students),
                if (status == RecitationService.rejected &&
                    reason.trim().isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Canaan.dangerTint,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: Canaan.danger
                              .withValues(alpha: 0.25)),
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
                if (status == RecitationService.pending) ...[
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: AdminPrimaryButton(
                          label: 'Approve Report',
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
                          label: 'Reject Report',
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

  Widget _infoBoxes(
      Map<String, dynamic> r, String status, Color color) {
    final boxes = [
      ('Date',
          RecitationService.prettyDate(r['date']?.toString()).split(',').first),
      ('Section', _prettySection(r['section']?.toString())),
      ('Teacher', (r['teacher_name'] ?? '').toString()),
      ('Status', RecitationService.label(status)),
    ];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 74,
      ),
      itemCount: boxes.length,
      itemBuilder: (_, i) => AdminCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        radius: 14,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(boxes[i].$1, style: Canaan.meta(11.5)),
            const SizedBox(height: 2),
            Text(boxes[i].$2,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Canaan.semi(14)),
          ],
        ),
      ),
    );
  }

  Widget _recitationSummary(Map<String, dynamic> r) {
    final cards = [
      ('${_num(r, 'recited_count')}', 'Recited', Canaan.teal,
          Icons.check_circle_rounded),
      ('${_num(r, 'half_recited_count')}', 'Half Recited',
          Canaan.warning, Icons.warning_amber_rounded),
      ('${_num(r, 'not_recited_count')}', 'Not Recited',
          Canaan.danger, Icons.cancel_rounded),
    ];
    return Column(
      children: [
        Row(
          children: [
            for (int i = 0; i < cards.length; i++) ...[
              Expanded(
                child: StatCard(
                  label: cards[i].$2,
                  value: cards[i].$1,
                  icon: cards[i].$4,
                  color: cards[i].$3,
                ),
              ),
              if (i < cards.length - 1) const SizedBox(width: 10),
            ],
          ],
        ),
        const SizedBox(height: 10),
        Text('Total Students: ${_num(r, 'total_students')}',
            style: Canaan.semi(14)),
      ],
    );
  }

  Widget _verseBox(String reference, String content) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Canaan.navy,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.menu_book_rounded,
                  size: 18, color: Colors.white),
              const SizedBox(width: 8),
              Text('MEMORY VERSE',
                  style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2,
                      color: Colors.white)),
            ],
          ),
          const SizedBox(height: 12),
          Text(reference,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Colors.white)),
          const SizedBox(height: 8),
          Text(content.isEmpty ? '' : '"$content"',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontStyle: FontStyle.italic,
                  height: 1.5,
                  color: Colors.white.withValues(alpha: 0.92))),
        ],
      ),
    );
  }

  Widget _studentCards(List students) {
    if (students.isEmpty) {
      return Text('No student details in this report.',
          style: GoogleFonts.poppins(
              fontSize: 13, color: Canaan.muted));
    }
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: students.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final s = students[i] is Map ? students[i] : {};
        final name = (s['name'] ?? '').toString();
        final st = RecitationService.norm(s['status']?.toString());
        final color = RecitationService.color(st);
        return AdminCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          radius: 14,
          child: Row(
            children: [
              PersonAvatar(name: name, color: color, radius: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Canaan.semi(14)),
              ),
              StatusPill(
                  text: RecitationService.label(st), color: color),
            ],
          ),
        );
      },
    );
  }

  void _confirmApprove(int reportId) async {
    final yes = await showAdminConfirm(
      context,
      title: 'Approve Memory Verse Report?',
      message:
          'Are you sure you want to approve this memory verse recitation report?',
      confirmLabel: 'Approve Report',
    );
    if (yes != true) return;
    final adminId = await _adminId();
    try {
      await RecitationService.approveReport(
          _client, reportId, adminId);
      await _fetch();
      _snack('Report approved.', Canaan.teal);
    } catch (e) {
      _snack('Could not approve. Please try again.', Canaan.danger);
    }
  }

  void _rejectDialog(int reportId) {
    final reasonController = TextEditingController();
    String? error;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: Colors.white,
          title: Text('Reject Memory Verse Report',
              style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700, fontSize: 17)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  'Please provide the reason for rejecting this report.',
                  style: GoogleFonts.poppins(
                      fontSize: 13.5, color: Canaan.muted)),
              const SizedBox(height: 12),
              TextField(
                controller: reasonController,
                maxLines: 4,
                style: Canaan.text(14),
                decoration: adminFieldDecoration(
                    hint: 'Enter rejection reason...').copyWith(
                  errorText: error,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel',
                  style: GoogleFonts.poppins(color: Canaan.muted)),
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
                  await RecitationService.rejectReport(_client, reportId,
                      adminId, reasonController.text.trim());
                  await _fetch();
                  _snack('Report rejected.', Canaan.danger);
                } catch (e) {
                  _snack('Could not reject. Please try again.', Canaan.danger);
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
              child: Text('Reject Report',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }
}

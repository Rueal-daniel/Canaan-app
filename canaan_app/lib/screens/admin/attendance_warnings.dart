import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/attendance_warning_service.dart';
import '../../widgets/admin_premium.dart';
import '../admin/student_details.dart';

/// Admin → Student Attendance Warnings.
///
/// Shows all students who meet absence/low-attendance thresholds across
/// every section, with filters for warning type and section.
class AdminAttendanceWarningsPage extends StatefulWidget {
  const AdminAttendanceWarningsPage({super.key});

  @override
  State<AdminAttendanceWarningsPage> createState() =>
      _AdminAttendanceWarningsPageState();
}

class _AdminAttendanceWarningsPageState
    extends State<AdminAttendanceWarningsPage> {
  List<AttendanceWarning> _allWarnings = [];
  List<AttendanceWarning> _filtered = [];
  String _filterType = 'all';
  String _filterSection = 'all';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadWarnings();
  }

  Future<void> _loadWarnings() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final warnings = await AttendanceWarningService.computeAllWarnings();
      if (!mounted) return;
      setState(() {
        _allWarnings = warnings;
        _applyFilters();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      adminSnack(context, 'Error loading warnings: $e', Canaan.danger);
    }
  }

  void _applyFilters() {
    var result = _allWarnings;
    if (_filterType != 'all') {
      result = result.where((w) => w.category == _filterType).toList();
    }
    if (_filterSection != 'all') {
      result = result.where((w) => w.section == _filterSection).toList();
    }
    if (!mounted) return;
    setState(() => _filtered = result);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar('Student Attendance Warnings'),
      body: RefreshIndicator(
        onRefresh: _loadWarnings,
        color: Canaan.royal,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Canaan.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Canaan.royal.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.warning_rounded,
                                  color: Canaan.royal,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Student Attendance Warnings',
                                      style: GoogleFonts.poppins(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        color: Canaan.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Students who need attention based on recent attendance.',
                                      style: GoogleFonts.poppins(
                                        fontSize: 13,
                                        color: Canaan.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // -- Filters -----------------------------------------
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _FilterChip(
                          label: 'All',
                          selected: _filterType == 'all',
                          onTap: () => setState(() {
                            _filterType = 'all';
                            _applyFilters();
                          }),
                        ),
                        _FilterChip(
                          label: 'Reminder',
                          selected: _filterType == 'reminder',
                          onTap: () => setState(() {
                            _filterType = 'reminder';
                            _applyFilters();
                          }),
                        ),
                        _FilterChip(
                          label: 'Warning',
                          selected: _filterType == 'warning',
                          onTap: () => setState(() {
                            _filterType = 'warning';
                            _applyFilters();
                          }),
                        ),
                        _FilterChip(
                          label: 'Follow-up',
                          selected: _filterType == 'followup',
                          onTap: () => setState(() {
                            _filterType = 'followup';
                            _applyFilters();
                          }),
                        ),
                        _FilterChip(
                          label: 'Low Attendance',
                          selected: _filterType == 'low_attendance',
                          onTap: () => setState(() {
                            _filterType = 'low_attendance';
                            _applyFilters();
                          }),
                        ),
                        _FilterChip(
                          label: 'Sub Junior',
                          selected: _filterSection == 'sub-junior',
                          onTap: () => setState(() {
                            _filterSection = 'sub-junior';
                            _applyFilters();
                          }),
                        ),
                        _FilterChip(
                          label: 'Junior',
                          selected: _filterSection == 'junior',
                          onTap: () => setState(() {
                            _filterSection = 'junior';
                            _applyFilters();
                          }),
                        ),
                        _FilterChip(
                          label: 'Senior',
                          selected: _filterSection == 'senior',
                          onTap: () => setState(() {
                            _filterSection = 'senior';
                            _applyFilters();
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // -- Warnings list -----------------------------------
                    if (_isLoading)
                      const AdminLoading()
                    else if (_filtered.isEmpty)
                      Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 64,
                              color: Canaan.teal,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No attendance warnings',
                              style: GoogleFonts.poppins(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: Canaan.ink,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'All students are attending well.',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: Canaan.muted,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _filtered.length,
                        itemBuilder: (_, i) => _WarningCard(
                          w: _filtered[i],
                          onSaveFollowUp: () => _saveFollowUp(_filtered[i]),
                          onOpenDetails: () => _openStudentDetails(),
                        ),
                      ),
                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openStudentDetails() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const StudentDetails(
          lockedSection: null,
          readOnly: true,
        ),
      ),
    );
  }

  Future<void> _saveFollowUp(AttendanceWarning w) async {
    final status = await showDialog<String>(
      context: context,
      builder: (_) => _FollowUpDialog(w: w),
    );
    if (status == null || !mounted) return;
    try {
      await AttendanceWarningService.saveFollowUp(
        studentId: w.studentId,
        warningType: w.category,
        followUpStatus: status,
        followUpNote: null,
      );
      if (!mounted) return;
      final idx = _allWarnings.indexWhere(
        (x) => x.studentId == w.studentId && x.category == w.category,
      );
      if (idx != -1) {
        setState(() {
          _allWarnings[idx].followUpStatus = status;
          _applyFilters();
        });
      }
      adminSnack(context, 'Follow-up updated.', Canaan.teal);
    } catch (_) {
      if (!mounted) return;
      adminSnack(context, 'Could not update follow-up.', Canaan.danger);
    }
  }
}

/// Filter chip for warning/section filters.
class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
        decoration: BoxDecoration(
          color: selected ? Canaan.royal : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? Canaan.royal : Canaan.border,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : Canaan.body,
          ),
        ),
      ),
    );
  }
}

/// Individual warning card — simple clean design.
class _WarningCard extends StatelessWidget {
  final AttendanceWarning w;
  final VoidCallback onSaveFollowUp;
  final VoidCallback onOpenDetails;
  const _WarningCard({
    required this.w,
    required this.onSaveFollowUp,
    required this.onOpenDetails,
  });

  @override
  Widget build(BuildContext context) {
    final photo = w.photoUrl != null && w.photoUrl!.isNotEmpty
        ? 'https://pjytoxyddfrsrkzappbb.supabase.co/storage/v1/object/public/student-photos/${w.photoUrl}'
        : null;

    return AdminCard(
      onTap: onOpenDetails,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header: avatar + name + category badge
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: Canaan.royal.withValues(alpha: 0.15),
                  backgroundImage: photo != null
                      ? NetworkImage(photo)
                      : null,
                  child: photo == null
                      ? Text(
                          w.fullName.isNotEmpty
                              ? w.fullName
                                  .split(' ')
                                  .map((p) => p[0])
                                  .take(2)
                                  .join()
                              : '?',
                          style: GoogleFonts.poppins(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: Canaan.royal,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              w.fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: Canaan.ink,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: w.categoryColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: w.categoryColor.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Text(
                              w.categoryLabel,
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: w.categoryColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            Icons.school_rounded,
                            size: 13,
                            color: Canaan.muted,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              w.section.isEmpty ? '—' : w.section.toUpperCase(),
                              style: GoogleFonts.poppins(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Canaan.muted,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Icon(
                            Icons.person_rounded,
                            size: 13,
                            color: Canaan.muted,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              w.teacherName ?? '—',
                              style: GoogleFonts.poppins(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Canaan.muted,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Stats row
            Row(
              children: [
                _StatChip(
                  label: 'Consecutive Absences',
                  value: '${w.consecutiveAbsences}',
                  color: w.categoryColor,
                ),
                const SizedBox(width: 8),
                _StatChip(
                  label: 'Attendance',
                  value: '${w.attendancePercent.toStringAsFixed(0)}%',
                  color: w.attendancePercent < 60
                      ? Canaan.danger
                      : Canaan.teal,
                ),
                const SizedBox(width: 8),
                _StatChip(
                  label: 'Last Attended',
                  value: w.lastAttendanceDate ?? '—',
                  color: Canaan.muted,
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Reason
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Canaan.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Canaan.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: Canaan.muted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      w.reason,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color: Canaan.body,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Follow-up status + action
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: w.followUpStatusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: w.followUpStatusColor.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Text(
                    'Follow-up: ${w.followUpStatusLabel}',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: w.followUpStatusColor,
                    ),
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: onSaveFollowUp,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.edit_rounded,
                          size: 15,
                          color: Canaan.royal,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Update Follow-up',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Canaan.royal,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _StatChip({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Canaan.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: Canaan.muted,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Follow-up status selection dialog.
class _FollowUpDialog extends StatefulWidget {
  final AttendanceWarning w;
  const _FollowUpDialog({required this.w});

  @override
  State<_FollowUpDialog> createState() => _FollowUpDialogState();
}

class _FollowUpDialogState extends State<_FollowUpDialog> {
  String? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.w.followUpStatus;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      contentPadding: const EdgeInsets.all(20),
      title: Text(
        'Update Follow-up',
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w700,
          fontSize: 17,
          color: Canaan.ink,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.w.fullName,
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
              fontSize: 15,
              color: Canaan.ink,
            ),
          ),
          const SizedBox(height: 20),
          ...[
            ('pending', 'Pending'),
            ('parent_contacted', 'Parent Contacted'),
            ('completed', 'Follow-up Completed'),
          ].map((e) => _StatusRow(
            value: e.$1,
            label: e.$2,
            selected: _selected == e.$1,
            onTap: () => setState(() => _selected = e.$1),
          )),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel',
              style: GoogleFonts.poppins(color: Canaan.muted)),
        ),
        ElevatedButton(
          onPressed: _selected == null ? null : () => Navigator.pop(context, _selected),
          style: ElevatedButton.styleFrom(
            backgroundColor: Canaan.royal,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _StatusRow extends StatelessWidget {
  final String value;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _StatusRow({
    required this.value,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: selected ? Canaan.royal : Colors.white,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: selected ? Canaan.royal : Canaan.border),
              ),
              child: selected
                  ? const Icon(Icons.check_rounded,
                      color: Colors.white, size: 16)
                  : null,
            ),
            const SizedBox(width: 12),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? Canaan.royal : Canaan.ink,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

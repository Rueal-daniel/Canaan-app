import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/attendance_warning_service.dart';
import '../../widgets/admin_premium.dart';
import '../../widgets/dashboard_design.dart';
import '../../widgets/teacher_design.dart';
import '../admin/student_details.dart';

/// Teacher → Student Attendance Warnings.
///
/// Shows warnings only for students in the teacher's assigned section.
class TeacherAttendanceWarningsPage extends StatefulWidget {
  final String section;
  const TeacherAttendanceWarningsPage({super.key, required this.section});

  @override
  State<TeacherAttendanceWarningsPage> createState() =>
      _TeacherAttendanceWarningsPageState();
}

class _TeacherAttendanceWarningsPageState
    extends State<TeacherAttendanceWarningsPage> {
  List<AttendanceWarning> _allWarnings = [];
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
      final all = await AttendanceWarningService.computeAllWarnings();
      final mine =
          all.where((w) => w.section == widget.section).toList();
      if (!mounted) return;
      setState(() {
        _allWarnings = mine;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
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
      builder: (_) => _TeacherFollowUpDialog(w: w),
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
        });
      }
      adminSnack(context, 'Follow-up updated.', const Color(0xFF0E9F6E));
    } catch (_) {
      if (!mounted) return;
      adminSnack(context, 'Could not update follow-up.', Colors.red);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sectionLabel =
        widget.section.isEmpty ? 'All Sections' : widget.section;

    return Scaffold(
      backgroundColor: TeacherColors.bg,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF2E1065), Color(0xFF6D28D9), Color(0xFFA78BFA)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          'Attendance Warnings',
          style: teacherHeading(17),
        ),
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadWarnings,
        color: TeacherColors.primary,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF2E1065), Color(0xFF6D28D9)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: TeacherColors.primary.withValues(alpha: 0.3),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.warning_rounded,
                                    color: Colors.white, size: 24),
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
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Section: $sectionLabel',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12.5,
                                        color: Colors.white.withValues(alpha: 0.9),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Students in your section who need attention based on recent attendance.',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    if (_isLoading)
                      const Padding(
                        padding: EdgeInsets.only(top: 40),
                        child: TeacherLoading(),
                      )
                    else if (_allWarnings.isEmpty)
                      TeacherEmptyState(
                        icon: Icons.check_circle_rounded,
                        title: 'No attendance warnings',
                        subtitle:
                            'All students in your section are attending well.',
                        iconColor: Colors.green,
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _allWarnings.length,
                        itemBuilder: (_, i) => _WarningCard(
                          w: _allWarnings[i],
                          onSaveFollowUp: () => _saveFollowUp(_allWarnings[i]),
                          onOpenDetails: _openStudentDetails,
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
}

/// Individual warning card (teacher version) — simple clean design.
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

    final accent = TeacherColors.primary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onOpenDetails,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: TeacherColors.cardDecoration(radius: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header: avatar + name + category badge
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: photo != null
                        ? ClipOval(
                            child: Image.network(
                              photo,
                              width: 52,
                              height: 52,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, __) =>
                                  Text(
                                    _initials(w.fullName),
                                    style: GoogleFonts.poppins(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: accent,
                                    ),
                                  ),
                          ),
                          )
                        : Center(
                            child: Text(
                              _initials(w.fullName),
                              style: GoogleFonts.poppins(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
                            ),
                          ),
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
                                  color: TeacherColors.ink,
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
                              color: TeacherColors.muted,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                w.section.isEmpty ? '—' : w.section.toUpperCase(),
                                style: GoogleFonts.poppins(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: TeacherColors.muted,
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
                        ? TeacherColors.danger
                        : TeacherColors.success,
                  ),
                  const SizedBox(width: 8),
                  _StatChip(
                    label: 'Last Attended',
                    value: w.lastAttendanceDate ?? '—',
                    color: TeacherColors.muted,
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Reason
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: TeacherColors.bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: TeacherColors.cardBorder),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: TeacherColors.muted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        w.reason,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          color: TeacherColors.muted,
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
                            color: Color(0xFF2E1065),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Update Follow-up',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF2E1065),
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
      ),
    );
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts[0].isEmpty) return '?';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts[0][0]}${parts[parts.length - 1][0]}'.toUpperCase();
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
          border: Border.all(color: TeacherColors.cardBorder),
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
                color: TeacherColors.muted,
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

/// Follow-up status selection dialog (teacher version).
class _TeacherFollowUpDialog extends StatefulWidget {
  final AttendanceWarning w;
  const _TeacherFollowUpDialog({required this.w});

  @override
  State<_TeacherFollowUpDialog> createState() => _TeacherFollowUpDialogState();
}

class _TeacherFollowUpDialogState extends State<_TeacherFollowUpDialog> {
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
        style: teacherHeading(17),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.w.fullName,
            style: teacherBody(15, weight: FontWeight.w600),
          ),
          const SizedBox(height: 20),
          ...[
            ('pending', 'Pending'),
            ('parent_contacted', 'Parent Contacted'),
            ('completed', 'Follow-up Completed'),
          ].map((e) => _TeacherStatusRow(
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
              style: teacherMeta(14)),
        ),
        ElevatedButton(
          onPressed: _selected == null ? null : () => Navigator.pop(context, _selected),
          style: ElevatedButton.styleFrom(
            backgroundColor: TeacherColors.primary,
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

class _TeacherStatusRow extends StatelessWidget {
  final String value;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _TeacherStatusRow({
    required this.value,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = TeacherColors.primary;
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
                color: selected ? accent : Colors.white,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: selected ? accent : TeacherColors.cardBorder),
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
                color: selected ? accent : TeacherColors.ink,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

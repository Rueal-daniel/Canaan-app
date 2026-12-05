import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/language_service.dart';
import '../../services/weekly_teacher_assignment_service.dart';
import '../../widgets/admin_premium.dart';
import '../../widgets/animations.dart';
import '../../widgets/dashboard_design.dart';

/// Teacher → My Teaching Schedule.
///
/// Shows only assignments belonging to the logged-in teacher, split into
/// Upcoming and Previous sections. Updates live when Admin creates or
/// changes an assignment (Supabase Realtime).
class TeacherMyTeachingSchedulePage extends StatefulWidget {
  final String teacherId;
  final String teacherName;
  const TeacherMyTeachingSchedulePage({
    super.key,
    required this.teacherId,
    required this.teacherName,
  });

  @override
  State<TeacherMyTeachingSchedulePage> createState() =>
      _TeacherMyTeachingSchedulePageState();
}

class _TeacherMyTeachingSchedulePageState
    extends State<TeacherMyTeachingSchedulePage> {
  List<Assignment> _assignments = [];
  bool _isLoading = true;
  StreamSubscription? _realtimeSub;

  @override
  void initState() {
    super.initState();
    _loadAssignments();
    _realtimeSub =
        WeeklyTeacherAssignmentService.watchMyAssignments(widget.teacherId)
            .listen((rows) {
      if (!mounted) return;
      setState(() {
        _assignments = rows;
        _isLoading = false;
      });
    });
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    super.dispose();
  }

  Future<void> _loadAssignments() async {
    final rows =
        await WeeklyTeacherAssignmentService.fetchMyAssignments(widget.teacherId);
    if (!mounted) return;
    setState(() {
      _assignments = rows;
      _isLoading = false;
    });
  }

  List<Assignment> get _upcoming {
    return _assignments.where((a) => a.isUpcoming).toList()
      ..sort((a, b) => a.assignmentDate.compareTo(b.assignmentDate));
  }

  List<Assignment> get _previous {
    return _assignments.where((a) => a.isPrevious).toList()
      ..sort((a, b) => b.assignmentDate.compareTo(a.assignmentDate));
  }

  Color _sectionColor(String section) {
    final s = section.trim().toLowerCase();
    if (s == 'sub-junior') return Canaan.purple;
    if (s == 'junior') return Canaan.royal;
    if (s == 'senior') return Canaan.teal;
    return Canaan.muted;
  }

  String _prettySection(String section) {
    final s = section.trim().toLowerCase();
    if (s == 'sub-junior' || s == 'sub junior') return 'Sub Junior';
    if (s == 'junior') return 'Junior';
    if (s == 'senior') return 'Senior';
    return section;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DashColors.bg,
      body: LangBuilder(
        builder: (_) => RefreshIndicator(
          onRefresh: _loadAssignments,
          color: const Color(0xFF7C3AED),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverAppBar(
                title: Text(tr('wtr_my_schedule'),
                    style: GoogleFonts.poppins(
                        fontSize: 20, fontWeight: FontWeight.w700,
                        color: Colors.white)),
                centerTitle: false,
                floating: false,
                pinned: true,
                elevation: 0,
                backgroundColor: const Color(0xFF1565C0),
                leading: Builder(
                  builder: (ctx) => IconButton(
                    icon: const Icon(Icons.arrow_back_rounded,
                        color: Colors.white),
                    tooltip: 'Back',
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.logout_rounded,
                        color: Colors.white),
                    tooltip: 'Log out',
                    onPressed: () => confirmLogout(context),
                  ),
                ],
              ),
              SliverToBoxAdapter(
                child: _isLoading
                    ? const Padding(
                        padding: EdgeInsets.only(top: 100),
                        child: Center(
                            child: CircularProgressIndicator(
                                color: Color(0xFF7C3AED))),
                      )
                    : Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(tr('wtr_my_schedule'),
                                style: GoogleFonts.poppins(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: DashColors.ink)),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Canaan.violet.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                      '${_upcoming.length} upcoming · ${_previous.length} previous',
                                      style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Canaan.violet)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),

                            // ---- My Next Teaching Day ----
                            if (_upcoming.isNotEmpty) ...[
                              FadeInSlide(
                                index: 1,
                                child: _nextTeachingDayCard(_upcoming.first),
                              ),
                              const SizedBox(height: 20),
                            ],

                            // ---- Upcoming Assignments ----
                            FadeInSlide(
                              index: _upcoming.isNotEmpty ? 2 : 1,
                              child: Text(tr('wtr_upcoming'),
                                  style: GoogleFonts.poppins(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: DashColors.ink)),
                            ),
                            const SizedBox(height: 12),
                            FadeInSlide(
                              index: _upcoming.isNotEmpty ? 3 : 2,
                              child: _upcoming.isEmpty
                                  ? _emptySection(
                                        icon: Icons.event_busy_rounded,
                                        title: tr('wtr_no_upcoming'),
                                        subtitle:
                                            'Your upcoming Saturday teaching assignments will appear here.',
                                      )
                                  : _assignmentList(_upcoming),
                            ),
                            const SizedBox(height: 24),

                            // ---- Previous Assignments ----
                            FadeInSlide(
                              index: _upcoming.isNotEmpty ? 4 : 3,
                              child: Text(tr('wtr_previous'),
                                  style: GoogleFonts.poppins(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: DashColors.ink)),
                            ),
                            const SizedBox(height: 12),
                            FadeInSlide(
                              index: _upcoming.isNotEmpty ? 5 : 4,
                              child: _previous.isEmpty
                                  ? _emptySection(
                                        icon: Icons.history_rounded,
                                        title: tr('wtr_no_previous'),
                                        subtitle:
                                            'Your past Saturday teaching assignments will appear here.',
                                      )
                                  : _assignmentList(_previous),
                            ),
                            const SizedBox(height: 30),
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

  Widget _nextTeachingDayCard(Assignment next) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: DashColors.cardBorder),
            gradient: LinearGradient(
              colors: [
                _sectionColor(next.section).withValues(alpha: 0.10),
                _sectionColor(next.section).withValues(alpha: 0.04),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Row(
            children: [
              PersonAvatar(
                name: next.teacherName,
                radius: 30,
                color: _sectionColor(next.section),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(tr('wtr_next_teaching_day'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: DashColors.muted)),
                        ),
                        StatusPill(
                          text: tr('wtr_status_upcoming'),
                          color: Canaan.teal,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(next.teacherName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: DashColors.ink)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.event_rounded,
                            size: 16, color: Canaan.muted),
                        const SizedBox(width: 6),
                        Text(next.prettySection,
                            style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Canaan.body)),
                        const SizedBox(width: 12),
                        const Icon(Icons.calendar_today_rounded,
                            size: 16, color: Canaan.muted),
                        const SizedBox(width: 6),
                        Text(next.prettyDate,
                            style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Canaan.body)),
                      ],
                    ),
                    if (next.instructions != null &&
                        next.instructions!.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.note_rounded,
                              size: 16, color: Canaan.muted),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(tr('wtr_instructions_label'),
                                    style: GoogleFonts.poppins(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: DashColors.muted)),
                                const SizedBox(height: 4),
                                Text(next.instructions!,
                                    style: GoogleFonts.poppins(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w500,
                                        color: DashColors.ink)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptySection({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: DashColors.cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF3EAF9),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, size: 30, color: Canaan.violet),
          ),
          const SizedBox(height: 12),
          Text(title,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: DashColors.ink)),
          const SizedBox(height: 4),
          Text(subtitle,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                  fontSize: 12.5, color: DashColors.muted)),
        ],
      ),
    );
  }

  Widget _assignmentList(List<Assignment> list) {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: list.length,
      itemBuilder: (ctx, i) {
        final a = list[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _assignmentCard(a),
        );
      },
    );
  }

  Widget _assignmentCard(Assignment a) {
    final isUpcoming = a.isUpcoming;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: DashColors.cardBorder),
          ),
          child: Row(
            children: [
              PersonAvatar(
                name: a.teacherName,
                radius: 22,
                color: _sectionColor(a.section),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(_prettySection(a.section),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: _sectionColor(a.section))),
                        ),
                        StatusPill(
                          text: isUpcoming
                              ? tr('wtr_status_upcoming')
                              : tr('wtr_status_previous'),
                          color: isUpcoming ? Canaan.teal : DashColors.muted,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(a.prettyDate,
                        style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: DashColors.ink)),
                    const SizedBox(height: 2),
                    Text(
                        '${tr('c_teacher')}: ${a.teacherName}',
                        style: Canaan.text(12.5, color: DashColors.muted)),
                    if (a.instructions != null && a.instructions!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(a.instructions!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Canaan.text(12.5, color: Canaan.body)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

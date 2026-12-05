import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/language_service.dart';
import '../../services/leave_service.dart';
import '../../services/progress_service.dart';
import '../../widgets/admin_premium.dart';
import '../../widgets/star_rating.dart';

/// Admin → Students → Student Progress → Evaluate.
///
/// Attendance + Memory Verse are shown read-only (automatically
/// calculated from existing records). Admin enters Class Participation
/// and Discipline (percentage + rating + optional comment) and picks
/// the overall 5-star rating, then saves.
class EvaluateStudentPage extends StatefulWidget {
  final String studentId;
  final String fullName;
  final String section;
  final String adminName;
  const EvaluateStudentPage({
    super.key,
    required this.studentId,
    required this.fullName,
    required this.section,
    this.adminName = '',
  });

  @override
  State<EvaluateStudentPage> createState() => _EvaluateStudentPageState();
}

class _EvaluateStudentPageState extends State<EvaluateStudentPage> {
  final _formKey = GlobalKey<FormState>();
  final _partPctController = TextEditingController();
  final _partCommentController = TextEditingController();
  final _discPctController = TextEditingController();
  final _discCommentController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  AttendanceSummary _attendance =
      const AttendanceSummary(total: 0, present: 0, absent: 0, percent: 0);
  MemorySummary _memory = const MemorySummary(
      total: 0, recited: 0, halfRecited: 0, notRecited: 0, percent: 0);
  String _partRating = ProgressService.ratingGood;
  String _discRating = ProgressService.ratingGood;
  int _stars = 0;

  String get _section =>
      LeaveService.normalizeSection(widget.section);

  String _prettySection(String s) {
    if (s == 'sub-junior') return 'Sub Junior';
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _partPctController.dispose();
    _partCommentController.dispose();
    _discPctController.dispose();
    _discCommentController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        ProgressService.attendanceFor(widget.fullName),
        ProgressService.memoryFor(
            widget.studentId, widget.section),
        ProgressService.evaluationFor(widget.studentId),
      ]);
      if (!mounted) return;
      final eval = results[2] as Map<String, dynamic>?;
      setState(() {
        _attendance = results[0] as AttendanceSummary;
        _memory = results[1] as MemorySummary;
        if (eval != null) {
          _partPctController.text =
              ProgressService.evalInt(eval, 'participation_percentage')
                  .toString();
          _discPctController.text =
              ProgressService.evalInt(eval, 'discipline_percentage')
                  .toString();
          _partCommentController.text =
              ProgressService.evalString(eval, 'participation_comment');
          _discCommentController.text =
              ProgressService.evalString(eval, 'discipline_comment');
          final pr = ProgressService.evalString(
              eval, 'participation_rating', ProgressService.ratingGood);
          final dr = ProgressService.evalString(
              eval, 'discipline_rating', ProgressService.ratingGood);
          if (ProgressService.ratings.contains(pr)) _partRating = pr;
          if (ProgressService.ratings.contains(dr)) _discRating = dr;
          final st = ProgressService.evalInt(eval, 'overall_star_rating');
          _stars = st.clamp(0, 5);
        } else {
          _partPctController.text = '0';
          _discPctController.text = '0';
        }
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _snack(String message, Color color) {
    adminSnack(context, message, color);
  }

  String? _pctValidator(String? v) {
    final n = int.tryParse((v ?? '').trim());
    if (n == null) return tr('pg_enter_pct');
    if (n < 0 || n > 100) return tr('pg_enter_pct');
    return null;
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      await ProgressService.saveEvaluation(
        studentId: widget.studentId,
        section: _section,
        participationPercent:
            int.parse(_partPctController.text.trim()),
        participationRating: _partRating,
        participationComment: _partCommentController.text,
        disciplinePercent: int.parse(_discPctController.text.trim()),
        disciplineRating: _discRating,
        disciplineComment: _discCommentController.text,
        stars: _stars,
        evaluatedBy: widget.adminName,
      );
      if (!mounted) return;
      _snack(tr('pg_saved'), Canaan.teal);
      Navigator.pop(context, true);
    } catch (e) {
      _snack('${tr('pg_save_fail')} ($e)', Canaan.danger);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar(
        tr('pg_eval_title'),
      ),
      body: _isLoading
          ? const AdminLoading()
          : Form(
              key: _formKey,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _identityCard(),
                    const SizedBox(height: 14),
                    _autoCard(
                      icon: Icons.calendar_month_rounded,
                      color: Canaan.teal,
                      title: 'Attendance',
                      subtitle: tr('pg_auto'),
                      percent: _attendance.percent,
                      detail:
                          '${_attendance.present} Present · ${_attendance.absent} Absent · ${_attendance.total} Sessions',
                    ),
                    const SizedBox(height: 12),
                    _autoCard(
                      icon: Icons.menu_book_rounded,
                      color: Canaan.violet,
                      title: 'Memory Verse Recitation',
                      subtitle: tr('pg_auto'),
                      percent: _memory.percent,
                      detail:
                          '${_memory.recited} Recited · ${_memory.halfRecited} Half · ${_memory.notRecited} Not · ${_memory.total} Verses',
                    ),
                    const SizedBox(height: 20),
                    SectionTitle(tr('pg_admin_eval')),
                    const SizedBox(height: 12),
                    _evalCard(
                      icon: Icons.waving_hand_rounded,
                      color: Canaan.warning,
                      title: tr('pg_participation'),
                      pctController: _partPctController,
                      rating: _partRating,
                      onRating: (v) =>
                          setState(() => _partRating = v),
                      commentController: _partCommentController,
                      commentHint:
                          'Participates actively in class activities...',
                    ),
                    const SizedBox(height: 12),
                    _evalCard(
                      icon: Icons.verified_user_rounded,
                      color: Canaan.teal,
                      title: tr('pg_discipline'),
                      pctController: _discPctController,
                      rating: _discRating,
                      onRating: (v) =>
                          setState(() => _discRating = v),
                      commentController: _discCommentController,
                      commentHint:
                          'Shows good behavior and follows classroom guidelines.',
                    ),
                    const SizedBox(height: 20),
                    _starsCard(),
                    const SizedBox(height: 20),
                    AdminPrimaryButton(
                      label: tr('pg_save'),
                      icon: Icons.save_rounded,
                      loading: _isSaving,
                      color: Canaan.teal,
                      onPressed: _save,
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _identityCard() {
    return AdminHeader(
      icon: Icons.person_rounded,
      title: widget.fullName,
      subtitle: '${tr('pg_eval_title')} · ${_prettySection(_section)}',
      accent: Canaan.royal,
    );
  }

  Widget _autoCard({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required double percent,
    required String detail,
  }) {
    return AdminCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Canaan.semi(15)),
                Text(subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Canaan.meta(12)),
                const SizedBox(height: 4),
                Text(detail,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Canaan.text(12.5)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(ProgressService.pctLabel(percent),
              style: GoogleFonts.poppins(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: color)),
        ],
      ),
    );
  }

  Widget _evalCard({
    required IconData icon,
    required Color color,
    required String title,
    required TextEditingController pctController,
    required String rating,
    required ValueChanged<String> onRating,
    required TextEditingController commentController,
    required String commentHint,
  }) {
    return AdminCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Canaan.semi(16)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          fieldLabel(tr('pg_pct')),
          TextFormField(
            controller: pctController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: Canaan.text(15),
            validator: _pctValidator,
            decoration: adminFieldDecoration(hint: '0 – 100').copyWith(
              suffixText: '%',
            ),
          ),
          const SizedBox(height: 12),
          fieldLabel(tr('pg_rating')),
          DropdownButtonFormField<String>(
            initialValue: rating,
            items: [
              for (final r in ProgressService.ratings)
                DropdownMenuItem(
                  value: r,
                  child: Text(ProgressService.ratingLabel(r),
                      style: GoogleFonts.poppins(fontSize: 14)),
                ),
            ],
            onChanged: (v) {
              if (v != null) onRating(v);
            },
            style: GoogleFonts.poppins(
                fontSize: 14, color: Canaan.ink),
            dropdownColor: Colors.white,
            decoration: adminFieldDecoration(),
          ),
          const SizedBox(height: 12),
          fieldLabel(tr('pg_comment')),
          TextFormField(
            controller: commentController,
            maxLines: 2,
            style: Canaan.text(14),
            decoration: adminFieldDecoration(hint: commentHint),
          ),
        ],
      ),
    );
  }

  Widget _starsCard() {
    return AdminCard(
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 18),
      child: Column(
        children: [
          Text(tr('pg_overall_rating'),
              style: Canaan.semi(16)),
          const SizedBox(height: 4),
          Text(tr('pg_star_hint'),
              textAlign: TextAlign.center,
              style: Canaan.meta(12)),
          const SizedBox(height: 12),
          StarPicker(
            stars: _stars,
            onChanged: (v) => setState(() => _stars = v),
          ),
          const SizedBox(height: 10),
          Text(
            _stars == 0
                ? tr('pg_not_rated')
                : '$_stars.0 / 5 · ${ProgressService.starLabel(_stars)}',
            style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Canaan.amberDark),
          ),
        ],
      ),
    );
  }
}

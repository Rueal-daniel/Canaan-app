import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/language_service.dart';
import '../../services/notification_service.dart';
import '../../services/weekly_teacher_assignment_service.dart';
import '../../widgets/admin_premium.dart';

/// Admin → Management → Weekly Teacher Rotation.
///
/// Admin assigns a responsible teacher for each section (Sub Junior /
/// Junior / Senior) every Saturday. Only one primary teacher per section
/// per Saturday. Teachers see their own assignments in "My Teaching
/// Schedule" and are notified when assigned or changed.
class WeeklyTeacherRotationPage extends StatefulWidget {
  final String adminName;
  const WeeklyTeacherRotationPage({super.key, this.adminName = ''});

  @override
  State<WeeklyTeacherRotationPage> createState() =>
      _WeeklyTeacherRotationPageState();
}

class _WeeklyTeacherRotationPageState
    extends State<WeeklyTeacherRotationPage> {
  final _instructionsController = TextEditingController();

  static const _sections = ['sub-junior', 'junior', 'senior'];

  String _selectedSection = 'sub-junior';
  DateTime? _selectedDate;
  String? _selectedTeacherId;
  String _selectedTeacherName = '';

  List<Map<String, dynamic>> _sectionTeachers = [];
  List<Assignment> _assignments = [];
  List<Assignment> _filtered = [];
  bool _isLoading = true;
  bool _saving = false;
  String? _suggestionTeacherId;
  String _suggestionTeacherName = '';

  // Filters for the assignment list.
  String _filterSection = 'all';
  String _filterTeacher = 'all';
  DateTime? _filterDate;

  StreamSubscription? _realtimeSub;

  @override
  void initState() {
    super.initState();
    _loadData();
    _realtimeSub = WeeklyTeacherAssignmentService.watchAllAssignments().listen(
      (rows) {
        if (!mounted) return;
        setState(() {
          _assignments = rows;
          _applyFilters();
        });
      },
    );
  }

  @override
  void dispose() {
    _instructionsController.dispose();
    _realtimeSub?.cancel();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      await Future.wait([
        _loadSectionTeachers(),
        _loadAssignments(),
      ]);
    } catch (_) {}
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _loadSectionTeachers() async {
    final teachers =
        await WeeklyTeacherAssignmentService.teachersInSection(_selectedSection);
    if (!mounted) return;
    setState(() => _sectionTeachers = teachers);
    // Auto-select first active teacher as a convenience (Admin can change).
    if (_sectionTeachers.isNotEmpty &&
        (_selectedTeacherId == null || _selectedTeacherId!.isEmpty)) {
      setState(() {
        _selectedTeacherId = _sectionTeachers.first['id']?.toString() ?? '';
        _selectedTeacherName =
            _sectionTeachers.first['full_name']?.toString() ?? '';
      });
    }
  }

  Future<void> _loadAssignments() async {
    final rows = await WeeklyTeacherAssignmentService.fetchAssignments();
    if (!mounted) return;
    setState(() {
      _assignments = rows;
      _applyFilters();
    });
  }

  void _applyFilters() {
    var result = _assignments;
    if (_filterSection != 'all' && _filterSection.isNotEmpty) {
      result = result.where((a) => a.section == _filterSection).toList();
    }
    if (_filterTeacher != 'all' && _filterTeacher.isNotEmpty) {
      result = result.where((a) => a.teacherId == _filterTeacher).toList();
    }
    if (_filterDate != null) {
      final fd = WeeklyTeacherAssignmentService.dateOnly(_filterDate!);
      result = result.where((a) {
        final ad = WeeklyTeacherAssignmentService.dateOnly(a.assignmentDate);
        return ad == fd;
      }).toList();
    }
    // Newest first for display.
    result.sort((a, b) =>
        b.assignmentDate.compareTo(a.assignmentDate));
    if (mounted) setState(() => _filtered = result);
  }

  void _onSectionChanged(String section) {
    if (section == _selectedSection) return;
    setState(() {
      _selectedSection = section;
      _selectedTeacherId = null;
      _selectedTeacherName = '';
      _instructionsController.clear();
      _suggestionTeacherId = null;
      _suggestionTeacherName = '';
    });
    _loadSectionTeachers();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365)),
      helpText: tr('wtr_select_date'),
    );
    if (picked == null || !mounted) return;
    // Only Saturdays are allowed.
    if (!WeeklyTeacherAssignmentService.isSaturday(picked)) {
      if (!mounted) return;
      adminSnack(context, tr('wtr_not_saturday'), Canaan.danger);
      return;
    }
    setState(() => _selectedDate = picked);
    _loadSuggestion(picked);
  }

  Future<void> _loadSuggestion(DateTime date) async {
    if (_selectedSection.isEmpty) return;
    setState(() => _suggestionTeacherName = tr('wtr_suggesting'));
    final suggestion = await WeeklyTeacherAssignmentService.suggestNextTeacher(
      section: _selectedSection,
      assignmentDate: date,
    );
    if (!mounted) return;
    if (suggestion == null) {
      setState(() {
        _suggestionTeacherId = null;
        _suggestionTeacherName = tr('wtr_no_suggestion');
      });
      return;
    }
    setState(() {
      _suggestionTeacherId = suggestion['teacher_id']?.toString() ?? '';
      _suggestionTeacherName =
          suggestion['teacher_name']?.toString() ?? '';
    });
    // Auto-fill the teacher dropdown with the suggestion (Admin can override).
    if (_suggestionTeacherId != null && _suggestionTeacherId!.isNotEmpty) {
      setState(() {
        _selectedTeacherId = _suggestionTeacherId;
        final t = _sectionTeachers.firstWhere(
          (t) => t['id']?.toString() == _suggestionTeacherId,
          orElse: () => <String, dynamic>{},
        );
        _selectedTeacherName =
            t.isNotEmpty ? (t['full_name'] ?? '').toString() : '';
      });
    }
  }

  void _onTeacherChanged(String? id, String name) {
    setState(() {
      _selectedTeacherId = id;
      _selectedTeacherName = name;
    });
  }

  Future<void> _assignTeacher() async {
    if (_selectedSection.isEmpty) {
      adminSnack(context, tr('wtr_select_section'), Canaan.danger);
      return;
    }
    if (_selectedTeacherId == null || _selectedTeacherId!.isEmpty) {
      adminSnack(context, tr('wtr_select_teacher'), Canaan.danger);
      return;
    }
    if (_selectedDate == null) {
      adminSnack(context, tr('wtr_select_date'), Canaan.danger);
      return;
    }

    setState(() => _saving = true);
    final assignedBy = await WeeklyTeacherAssignmentService.currentAdminId();
    final result = await WeeklyTeacherAssignmentService.createAssignment(
      teacherId: _selectedTeacherId!,
      teacherName: _selectedTeacherName,
      section: _selectedSection,
      assignmentDate: _selectedDate!,
      instructions: _instructionsController.text.trim().isEmpty
          ? null
          : _instructionsController.text.trim(),
      assignedBy: assignedBy,
    );
    setState(() => _saving = false);

    if (!mounted) return;
    if (result.id == null) {
      adminSnack(context, result.error ?? 'Could not assign teacher. Please try again.', Canaan.danger);
      return;
    }
    final id = result.id!;

    adminSnack(context, tr('wtr_assigned'), Canaan.success);

    // Notify the selected teacher.
    try {
      await NotificationService.teacherAssignmentAssigned(
        assignmentId: id,
        teacherId: _selectedTeacherId!,
        teacherName: _selectedTeacherName,
        section: _selectedSection,
        assignmentDate: WeeklyTeacherAssignmentService.shortDate(_selectedDate!),
      );
    } catch (_) {}

    // Reset form.
    setState(() {
      _selectedTeacherId = null;
      _selectedTeacherName = '';
      _instructionsController.clear();
      _selectedDate = null;
      _suggestionTeacherId = null;
      _suggestionTeacherName = '';
    });
    await _loadAssignments();
  }

  Future<void> _editAssignment(Assignment a) async {
    String teacherId = a.teacherId;
    String section = a.section;
    DateTime date = a.assignmentDate;
    String instructions = a.instructions ?? '';

    final teachers = await WeeklyTeacherAssignmentService.teachersInSection(section);
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20)),
          title: Text(tr('c_edit'),
              style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700, fontSize: 17)),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  fieldLabel(tr('wtr_teacher')),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: teacherId.isNotEmpty ? teacherId : null,
                    items: teachers
                        .map((t) => DropdownMenuItem(
                              value: t['id']?.toString() ?? '',
                              child: Text(
                                  '${t['full_name'] ?? ''}  ${_sectionBadgeText((t['section'] ?? '').toString())}'),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() => teacherId = v ?? ''),
                    decoration: adminFieldDecoration(
                        hint: tr('wtr_select_teacher')),
                  ),
                  const SizedBox(height: 14),
                  fieldLabel(tr('wtr_section')),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: section,
                    items: _sections.map((s) {
                      final label = s == 'sub-junior'
                          ? tr('sec_sub')
                          : s == 'junior'
                              ? tr('sec_jun')
                              : tr('sec_sen');
                      return DropdownMenuItem(value: s, child: Text(label));
                    }).toList(),
                    onChanged: (v) => setState(() => section = v ?? section),
                    decoration: adminFieldDecoration(hint: tr('wtr_select_section')),
                  ),
                  const SizedBox(height: 14),
                  fieldLabel(tr('wtr_saturday')),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: date,
                        firstDate: DateTime.now()
                            .subtract(const Duration(days: 365)),
                        lastDate: DateTime.now()
                            .add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        if (!WeeklyTeacherAssignmentService.isSaturday(picked)) {
                          adminSnack(context, tr('wtr_not_saturday'), Canaan.danger);
                        } else {
                          setState(() => date = picked);
                        }
                      }
                    },
                    child: InputDecorator(
                      decoration: adminFieldDecoration(
                        hint: '${WeeklyTeacherAssignmentService.shortDate(date)}  (Saturday)',
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(WeeklyTeacherAssignmentService.shortDate(date),
                              style: Canaan.text(14, color: Canaan.ink)),
                          const Icon(Icons.calendar_today_rounded,
                              size: 18, color: Canaan.muted),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  fieldLabel(tr('wtr_instructions')),
                  const SizedBox(height: 8),
                  TextFormField(
                    initialValue: instructions,
                    maxLines: 2,
                    decoration: adminFieldDecoration(
                        hint: tr('wtr_instructions_hint')),
                    onChanged: (v) => instructions = v,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('c_cancel'),
                  style: GoogleFonts.poppins(color: Canaan.muted)),
            ),
            ElevatedButton(
              onPressed: () async {
                if (teacherId.isEmpty) {
                  adminSnack(context, tr('wtr_select_teacher'), Canaan.danger);
                  return;
                }
                if (!WeeklyTeacherAssignmentService.isSaturday(date)) {
                  adminSnack(context, tr('wtr_not_saturday'), Canaan.danger);
                  return;
                }
                if (!context.mounted) return;
                Navigator.pop(ctx, true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Canaan.royal,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              child: Text(tr('c_save'),
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;

    // Resolve teacher name.
    String teacherName = a.teacherName;
    try {
      final t = _sectionTeachers.firstWhere(
        (t) => t['id']?.toString() == teacherId,
        orElse: () => <String, dynamic>{},
      );
      if (t.isNotEmpty) {
        teacherName = (t['full_name'] ?? a.teacherName).toString();
      } else {
        final all =
            await WeeklyTeacherAssignmentService.teachersInSection(section);
        final found = all.firstWhere(
          (t) => t['id']?.toString() == teacherId,
          orElse: () => <String, dynamic>{},
        );
        if (found.isNotEmpty) {
          teacherName = (found['full_name'] ?? a.teacherName).toString();
        }
      }
    } catch (_) {}

    final ok = await WeeklyTeacherAssignmentService.updateAssignment(
      id: a.id,
      teacherId: teacherId,
      teacherName: teacherName,
      section: section,
      assignmentDate: date,
      instructions: instructions.isEmpty ? null : instructions,
    );
    if (!mounted) return;
    if (ok) {
      adminSnack(context, tr('wtr_updated'), Canaan.success);
      await _loadAssignments();
    } else {
      adminSnack(context, 'Could not update. Please try again.', Canaan.danger);
    }
  }

  Future<void> _confirmDelete(Assignment a) async {
    final yes = await showAdminConfirm(
      context,
      title: tr('wtr_confirm_delete_title'),
      message: tr('wtr_confirm_delete_msg'),
      confirmLabel: tr('c_delete'),
      danger: true,
      cancelLabel: tr('c_cancel'),
    );
    if (yes != true) return;
    final ok = await WeeklyTeacherAssignmentService.deleteAssignment(a.id);
    if (!mounted) return;
    if (ok) {
      adminSnack(context, tr('wtr_deleted'), Canaan.success);
      await _loadAssignments();
    } else {
      adminSnack(context, 'Could not delete. Please try again.', Canaan.danger);
    }
  }

  void _viewAssignment(Assignment a) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.5,
        maxChildSize: 0.9,
        expand: false,
        builder: (ctx, scrollController) => Container(
          decoration: const BoxDecoration(
            color: Canaan.bg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SingleChildScrollView(
            controller: scrollController,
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
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Center(
                  child: PersonAvatar(
                    name: a.teacherName,
                    radius: 40,
                    color: _sectionColor(a.section),
                  ),
                ),
                const SizedBox(height: 14),
                Center(
                  child: Text(a.teacherName,
                      style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Canaan.ink)),
                ),
                const SizedBox(height: 6),
                Center(
                  child: StatusPill(
                    text: a.prettySection,
                    color: _sectionColor(a.section),
                  ),
                ),
                const SizedBox(height: 24),
                const SectionTitle('Assignment Details'),
                const SizedBox(height: 16),
                AdminCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _detailRow('Teacher', a.teacherName),
                      const SizedBox(height: 10),
                      _detailRow('Section', a.prettySection),
                      const SizedBox(height: 10),
                      _detailRow('Saturday Date', a.prettyDate),
                      const SizedBox(height: 10),
                      _detailRow('Short Date', a.shortDate),
                      const SizedBox(height: 10),
                      _detailRow('Status', a.isUpcoming
                          ? tr('wtr_status_upcoming')
                          : tr('wtr_status_previous')),
                      if (a.instructions != null &&
                          a.instructions!.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        _detailRow('Instructions', a.instructions!),
                      ],
                      const SizedBox(height: 10),
                      _detailRow('Assigned On',
                          '${WeeklyTeacherAssignmentService.prettyDate(a.createdAt)}'),
                      const SizedBox(height: 10),
                      _detailRow('Last Updated',
                          '${WeeklyTeacherAssignmentService.prettyDate(a.updatedAt)}'),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: AdminOutlineButton(
                    label: 'Done',
                    color: Canaan.royal,
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _sectionBadgeText(String section) {
    final s = section.trim().toLowerCase();
    if (s == 'sub-junior') return 'Sub Jr';
    if (s == 'junior') return 'Jun';
    if (s == 'senior') return 'Sen';
    return section;
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label,
                style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Canaan.muted)),
          ),
          Expanded(
            child: Text(value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                    fontSize: 13, color: Canaan.body)),
          ),
        ],
      ),
    );
  }

  Color _sectionColor(String section) {
    final s = section.trim().toLowerCase();
    if (s == 'sub-junior') return Canaan.purple;
    if (s == 'junior') return Canaan.royal;
    if (s == 'senior') return Canaan.teal;
    return Canaan.muted;
  }

  Color _statusColor(String status) {
    return status == WeeklyTeacherAssignmentService.statusUpcoming
        ? Canaan.teal
        : Canaan.muted;
  }

  Widget _buildFilterChip(String label, bool selected, VoidCallback onTap) {
    return FilterChip(
      label: Text(label, style: GoogleFonts.poppins(fontSize: 12)),
      selected: selected,
      onSelected: (_) => onTap(),
      backgroundColor: Colors.white,
      selectedColor: Canaan.royal.withValues(alpha: 0.15),
      checkmarkColor: Canaan.royal,
      side: BorderSide(
          color: selected ? Canaan.royal : Canaan.border, width: 1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: tr('wtr_title'),
      body: LangBuilder(
        builder: (_) => _isLoading
            ? const AdminLoading()
            : SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AdminHeader(
                      icon: Icons.event_repeat_rounded,
                      title: tr('wtr_title'),
                      subtitle: tr('wtr_sub'),
                      accent: Canaan.violet,
                    ),
                    const SizedBox(height: 20),

                    // ---- Assignment form ----
                    SectionTitle(tr('wtr_assignments'),
                        accent: Canaan.violet),
                    const SizedBox(height: 16),

                    AdminCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Section tabs.
                          Row(
                            children: _sections.map((s) {
                              final label = s == 'sub-junior'
                                  ? tr('sec_sub')
                                  : s == 'junior'
                                      ? tr('sec_jun')
                                      : tr('sec_sen');
                              final selected = _selectedSection == s;
                              return Expanded(
                                child: GestureDetector(
                                  onTap: () => _onSectionChanged(s),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? Canaan.violet
                                          : Colors.white.withValues(
                                              alpha: 0.5),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                          color: selected
                                              ? Canaan.violet
                                              : Canaan.border,
                                          width: 1),
                                    ),
                                    child: Text(label,
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.poppins(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: selected
                                              ? Colors.white
                                              : Canaan.body,
                                        )),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 18),

                          fieldLabel(tr('wtr_saturday')),
                          const SizedBox(height: 8),
                          InkWell(
                            onTap: _pickDate,
                            child: InputDecorator(
                              decoration: adminFieldDecoration(
                                hint: _selectedDate == null
                                    ? tr('wtr_select_date')
                                    : '${WeeklyTeacherAssignmentService.shortDate(_selectedDate!)}  (Saturday)',
                                suffixIcon: const Icon(
                                    Icons.calendar_today_rounded,
                                    color: Canaan.royal, size: 20),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    _selectedDate == null
                                        ? tr('wtr_select_date')
                                        : WeeklyTeacherAssignmentService.prettyDate(_selectedDate!),
                                    style: Canaan.text(14,
                                        color: Canaan.ink),
                                  ),
                                  const Icon(Icons.edit_calendar_rounded,
                                      size: 18, color: Canaan.muted),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          fieldLabel(tr('wtr_teacher')),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String>(
                            value: _selectedTeacherId != null &&
                                    _selectedTeacherId!.isNotEmpty
                                ? _selectedTeacherId
                                : null,
                            items: _sectionTeachers.map((t) {
                              final status = (t['status'] ?? 'active')
                                  .toString()
                                  .trim()
                                  .toLowerCase();
                              return DropdownMenuItem(
                                value: t['id']?.toString() ?? '',
                                child: Row(
                                  children: [
                                    PersonAvatar(
                                      name: (t['full_name'] ?? '').toString(),
                                      photoUrl: '',
                                      radius: 14,
                                      color: _sectionColor(
                                          (t['section'] ?? '').toString()),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        '${t['full_name'] ?? ''}'
                                        '${status != 'active' ? ' (suspended)' : ''}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Canaan.text(13,
                                            color: status != 'active'
                                                ? Canaan.danger
                                                : Canaan.body),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                            onChanged: (v) {
                              if (v == null) return;
                              final t = _sectionTeachers.firstWhere(
                                (x) => x['id']?.toString() == v,
                                orElse: () => <String, dynamic>{},
                              );
                              _onTeacherChanged(
                                  v, (t['full_name'] ?? '').toString());
                            },
                            decoration: adminFieldDecoration(
                                hint: tr('wtr_select_teacher')),
                            isExpanded: true,
                          ),
                          const SizedBox(height: 16),

                          fieldLabel(tr('wtr_instructions')),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _instructionsController,
                            maxLines: 2,
                            decoration: adminFieldDecoration(
                                hint: tr('wtr_instructions_hint')),
                          ),
                          const SizedBox(height: 18),

                          // Suggest next teacher.
                          if (_selectedDate != null &&
                              _selectedSection.isNotEmpty)
                            Row(
                              children: [
                                const Icon(Icons.lightbulb_rounded,
                                    color: Canaan.amberDark, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _suggestionTeacherId == null
                                        ? ''
                                        : '${tr('wtr_suggest')}: $_suggestionTeacherName',
                                    style: GoogleFonts.poppins(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: Canaan.body),
                                  ),
                                ),
                                if (_suggestionTeacherId != null &&
                                    _suggestionTeacherId!.isNotEmpty)
                                  MiniAction(
                                    label: 'Use',
                                    icon: Icons.auto_awesome_rounded,
                                    color: Canaan.amberDark,
                                    onTap: () {
                                      setState(() {
                                        _selectedTeacherId =
                                            _suggestionTeacherId;
                                        _selectedTeacherName =
                                            _suggestionTeacherName;
                                      });
                                    },
                                  ),
                              ],
                            ),
                          const SizedBox(height: 18),

                          AdminPrimaryButton(
                            label: tr('wtr_assign'),
                            icon: Icons.person_add_rounded,
                            loading: _saving,
                            onPressed: _saving ? null : _assignTeacher,
                            color: Canaan.violet,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ---- Assignment list with filters ----
                    Row(
                      children: [
                        Expanded(
                          child: SectionTitle(
                              '${tr('wtr_assignments')} (${_filtered.length})',
                              accent: Canaan.violet),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Filter chips.
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildFilterChip(tr('wtr_filter_all'),
                              _filterSection == 'all', () {
                            setState(() {
                              _filterSection = 'all';
                              _filterTeacher = 'all';
                              _filterDate = null;
                              _applyFilters();
                            });
                          }),
                          const SizedBox(width: 8),
                          ..._sections.map((s) {
                            final label = s == 'sub-junior'
                                ? tr('sec_sub')
                                : s == 'junior'
                                    ? tr('sec_jun')
                                    : tr('sec_sen');
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: _buildFilterChip(label,
                                  _filterSection == s, () {
                                setState(() {
                                  _filterSection = s;
                                  _applyFilters();
                                });
                              }),
                            );
                          }),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    if (_filtered.isEmpty)
                      AdminEmpty(
                        icon: Icons.event_busy_rounded,
                        title: tr('wtr_no_assignments'),
                        subtitle: tr('wtr_no_assignments_sub'),
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _filtered.length,
                        itemBuilder: (ctx, i) {
                          final a = _filtered[i];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _assignmentCard(a),
                          );
                        },
                      ),
                    const SizedBox(height: 30),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _assignmentCard(Assignment a) {
    final isUpcoming = a.isUpcoming;
    return AdminCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top row: avatar + teacher name + actions
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              PersonAvatar(
                name: a.teacherName,
                radius: 26,
                color: _sectionColor(a.section),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.teacherName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Canaan.ink)),
                    const SizedBox(height: 2),
                    Text(a.prettySection,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _sectionColor(a.section))),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MiniAction(
                    label: tr('c_view'),
                    icon: Icons.visibility_rounded,
                    color: Canaan.teal,
                    onTap: () => _viewAssignment(a),
                  ),
                  const SizedBox(height: 6),
                  MiniAction(
                    label: tr('c_edit'),
                    icon: Icons.edit_rounded,
                    color: Canaan.royal,
                    onTap: () => _editAssignment(a),
                  ),
                  const SizedBox(height: 6),
                  MiniAction(
                    label: tr('c_delete'),
                    icon: Icons.delete_rounded,
                    color: Canaan.danger,
                    onTap: () => _confirmDelete(a),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(color: Canaan.border, height: 1),
          const SizedBox(height: 14),

          // Middle row: date + status
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Canaan.skyTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.calendar_today_rounded,
                        size: 16, color: Canaan.royal),
                    const SizedBox(width: 6),
                    Text(a.prettyDate,
                        style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Canaan.royal)),
                  ],
                ),
              ),
              const Spacer(),
              StatusPill(
                text: isUpcoming
                    ? tr('wtr_status_upcoming')
                    : tr('wtr_status_previous'),
                color: _statusColor(a.status),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Instructions (if any)
          if (a.instructions != null && a.instructions!.isNotEmpty) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Canaan.warningTint,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.note_rounded,
                      size: 16, color: Canaan.amberDark),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(tr('wtr_instructions_label'),
                              style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Canaan.amberDark)),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Canaan.warning.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text('Admin',
                                style: GoogleFonts.poppins(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                    color: Canaan.amberDark)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(a.instructions!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Canaan.text(13, color: Canaan.body)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

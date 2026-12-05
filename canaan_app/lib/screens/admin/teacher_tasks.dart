import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/task_service.dart';
import '../../widgets/admin_premium.dart';
import '../../widgets/animations.dart';
import 'teacher_task_form.dart';

/// Admin Dashboard → Teachers → Teacher Tasks.
///
/// Full monitoring: summary counts, filters (teacher / section /
/// status / type + search), per-teacher assignment cards with edit /
/// delete. Live via Supabase Realtime.
class AdminTeacherTasksPage extends StatefulWidget {
  final String adminName;
  const AdminTeacherTasksPage({super.key, this.adminName = ''});

  @override
  State<AdminTeacherTasksPage> createState() => _AdminTeacherTasksPageState();
}

class _AdminTeacherTasksPageState extends State<AdminTeacherTasksPage> {
  final _client = Supabase.instance.client;
  final _searchController = TextEditingController();

  List<TaskAssignment> _all = [];
  List<Map<String, dynamic>> _teachers = [];
  bool _isLoading = true;
  String? _loadError;

  String _search = '';
  String _teacherFilter = 'all';
  String _sectionFilter = 'all';
  String _statusFilter = 'all';
  String _typeFilter = 'all';

  final List<StreamSubscription> _subs = [];
  Timer? _refetchDebounce;
  bool _fetching = false;

  @override
  void initState() {
    super.initState();
    _fetch();
    _watch();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _refetchDebounce?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  void _scheduleRefetch() {
    _refetchDebounce?.cancel();
    _refetchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      _fetch(silent: true);
    });
  }

  void _watch() {
    void listen(String table) {
      try {
        _subs.add(_client
            .from(table)
            .stream(primaryKey: ['id'])
            .listen((_) {
              if (!mounted) return;
              _scheduleRefetch();
            }, onError: (_) {}));
      } catch (_) {}
    }

    listen(TaskService.tasksTable);
    listen(TaskService.assignTable);
  }

  Future<void> _fetch({bool silent = false}) async {
    if (_fetching) return;
    _fetching = true;
    if (!silent && mounted) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }
    try {
      final results = await Future.wait([
        TaskService.fetchAll(),
        TaskService.teachersIn(null),
      ]);
      if (!mounted) return;
      setState(() {
        _all = results[0] as List<TaskAssignment>;
        _teachers = results[1] as List<Map<String, dynamic>>;
        _isLoading = false;
        _loadError = null;
      });
    } catch (e) {
      if (mounted && !silent) {
        setState(() {
          _isLoading = false;
          _loadError = 'Could not load tasks. ($e)';
        });
      }
    } finally {
      _fetching = false;
    }
  }

  void _snack(String message, Color color) {
    adminSnack(context, message, color);
  }

  // -- filtering ------------------------------------------------------------------

  List<String> get _typeOptions {
    final set = <String>{};
    for (final a in _all) {
      if (a.taskType.trim().isNotEmpty) set.add(a.taskType.trim());
    }
    final list = set.toList()..sort();
    return ['all', ...list];
  }

  List<TaskAssignment> get _visible {
    final q = _search.trim().toLowerCase();
    return _all.where((a) {
      if (_teacherFilter != 'all' && a.teacherId != _teacherFilter) {
        return false;
      }
      if (_sectionFilter != 'all' &&
          TaskService.normalizeSection(a.section) != _sectionFilter) {
        return false;
      }
      if (_statusFilter != 'all' && a.bucket != _statusFilter) return false;
      if (_typeFilter != 'all' && a.taskType.trim() != _typeFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        final hay =
            '${a.title} ${a.teacherName} ${a.description}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  int _count(String bucket) =>
      _all.where((a) => a.bucket == bucket).length;
  int get _overdue =>
      _all.where((a) => a.bucket == 'overdue').length;

  // -- actions ----------------------------------------------------------------------

  Future<void> _openForm({TaskAssignment? existing}) async {
    final saved = await Navigator.push(
      context,
      SlidePageRoute(
        page: TeacherTaskFormPage(
          adminName: widget.adminName,
          existingTaskId: existing?.taskId,
          initialTitle: existing?.title ?? '',
          initialDescription: existing?.description ?? '',
          initialType: existing?.taskType ?? 'Other',
          initialSection: existing == null
              ? ''
              : TaskService.normalizeSection(existing.section),
          initialDue: TaskService.parseDate(existing?.dueDate) ??
              TaskService.defaultDueDate(),
        ),
      ),
    );
    if (saved == true && mounted) _fetch(silent: true);
  }

  Future<void> _confirmDelete(TaskAssignment a) async {
    final yes = await showAdminConfirm(
      context,
      title: 'Delete Task?',
      message: '"${a.title}" and its assignments will be permanently removed.',
      confirmLabel: 'Delete',
      danger: true,
    );
    if (yes != true) return;
    final ok = await TaskService.deleteTask(a.taskId);
    if (!mounted) return;
    _snack(ok ? 'Task deleted.' : 'Could not delete. Please try again.',
        ok ? Canaan.teal : Canaan.danger);
    if (ok) _fetch(silent: true);
  }

  void _viewDetails(TaskAssignment a) {
    final msgController = TextEditingController();
    var warnings = <Map<String, dynamic>>[];
    var warningsLoading = true;
    var warningsStarted = false;
    var sending = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          if (!warningsStarted) {
            warningsStarted = true;
            TaskService.warningsForAssignment(a.id).then((w) {
              if (ctx.mounted) {
                setD(() {
                  warnings = w;
                  warningsLoading = false;
                });
              }
            });
          }

          Future<void> sendWarning() async {
            final text = msgController.text.trim();
            if (text.isEmpty) {
              _snack('Please write the warning message first.',
                  Canaan.warning);
              return;
            }
            if (sending) return;
            setD(() => sending = true);
            try {
              final ok = await TaskService.sendWarning(
                assignmentId: a.id,
                taskId: a.taskId,
                teacherId: a.teacherId,
                teacherName: a.teacherName,
                taskTitle: a.title,
                message: text,
                createdBy: widget.adminName,
              );
              if (!ctx.mounted) return;
              if (ok) {
                msgController.clear();
                final fresh =
                    await TaskService.warningsForAssignment(a.id);
                if (!ctx.mounted) return;
                setD(() => warnings = fresh);
                _snack('⚠️ Warning sent to ${a.teacherName}.',
                    Canaan.teal);
              } else {
                _snack('Could not send. Please try again.', Canaan.danger);
              }
            } catch (_) {
              _snack('Could not send. Please try again.', Canaan.danger);
            } finally {
              if (ctx.mounted) setD(() => sending = false);
            }
          }

          return AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.white,
        title: Text(a.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
                fontWeight: FontWeight.w700, fontSize: 17)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _detailRow('Teacher', a.teacherName),
              _detailRow('Section',
                  TaskService.prettySection(a.section)),
              _detailRow('Type',
                  a.taskType.isEmpty ? 'Other' : a.taskType),
              _detailRow('Due',
                  '${TaskService.prettyDate(a.dueDate)} (${TaskService.dueLabel(a.dueDate)})'),
              _detailRow('Status',
                  '${TaskService.statusLabel(a.status)}${a.overdue ? ' · Overdue' : ''}'),
              if (a.isCompleted && a.completedAt.isNotEmpty)
                _detailRow('Completed',
                    TaskService.prettyDate(a.completedAt)),
              if (a.description.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(a.description,
                    style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        height: 1.6,
                        color: Canaan.body)),
              ],
              // -- overdue warning box -----------------------------------
              if (a.overdue) ...[
                const SizedBox(height: 14),
                Container(height: 1, color: Canaan.border),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded,
                        color: Canaan.danger, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('Send Warning to Teacher',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: Canaan.ink)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'This task is ${TaskService.dueLabel(a.dueDate).toLowerCase()}. '
                  'Write a warning — it appears in the teacher\'s task instantly.',
                  style: GoogleFonts.poppins(
                      fontSize: 12.5, color: Canaan.muted),
                ),
                const SizedBox(height: 10),
                if (warningsLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Center(
                        child: SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Canaan.royal))),
                  )
                else if (warnings.isNotEmpty) ...[
                  for (final wmn in warnings)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Canaan.dangerTint,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: Canaan.danger
                                .withValues(alpha: 0.25)),
                      ),
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text((wmn['message'] ?? '').toString(),
                              style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  height: 1.5,
                                  color: Canaan.ink)),
                          const SizedBox(height: 4),
                          Text(
                            TaskService.prettyDate(
                                (wmn['created_at'] ?? '')
                                    .toString()),
                            style: GoogleFonts.poppins(
                                fontSize: 11,
                                color: Canaan.muted),
                          ),
                        ],
                      ),
                    ),
                ],
                TextField(
                  controller: msgController,
                  maxLines: 3,
                  maxLength: 500,
                  style: GoogleFonts.poppins(fontSize: 13.5),
                  decoration: adminFieldDecoration(
                    hint: 'e.g. Please complete this task by tomorrow…',
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: sending ? null : sendWarning,
                    icon: sending
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.5))
                        : const Icon(Icons.send_rounded, size: 18),
                    label: Text('Send Warning',
                        style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w700)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Canaan.danger,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor:
                          Canaan.danger
                              .withValues(alpha: 0.5),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Close',
                style: GoogleFonts.poppins(color: Canaan.muted)),
          ),
          TextButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              _openForm(existing: a);
            },
            icon: const Icon(Icons.edit_rounded,
                size: 18, color: Canaan.royal),
            label: Text('Edit',
                style: GoogleFonts.poppins(
                    color: Canaan.royal,
                    fontWeight: FontWeight.w600)),
          ),
          TextButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              _confirmDelete(a);
            },
            icon: const Icon(Icons.delete_rounded,
                size: 18, color: Canaan.danger),
            label: Text('Delete',
                style: GoogleFonts.poppins(
                    color: Canaan.danger,
                    fontWeight: FontWeight.w600)),
          ),
        ],
          );
        },
      ),
    ).then((_) => msgController.dispose());
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: Text(label,
                style: GoogleFonts.poppins(
                    fontSize: 12.5, color: Canaan.muted)),
          ),
          Expanded(
            child: Text(value.isEmpty ? '—' : value,
                style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: Canaan.ink)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar('Teacher Tasks'),
      body: RefreshIndicator(
        color: Canaan.royal,
        onRefresh: () => _fetch(),
        child: _isLoading
            ? const AdminLoading()
            : _loadError != null
                ? SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    child: AdminErrorState(
                      message: _loadError ?? '',
                      onRetry: () => _fetch(),
                    ),
                  )
                : SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const AdminHeader(
                          icon: Icons.task_rounded,
                          title: 'Teacher Tasks',
                          subtitle: 'Assign work and monitor teacher progress.',
                          accent: Canaan.royal,
                        ),
                        const SizedBox(height: 12),
                        AdminPrimaryButton(
                          label: '+ Add Teacher Task',
                          icon: Icons.add_rounded,
                          onPressed: () => _openForm(),
                        ),
                        const SizedBox(height: 16),
                        _statsGrid(),
                        const SizedBox(height: 16),
                        _filters(),
                        const SizedBox(height: 12),
                        Text(
                          'Assignments (${_visible.length})',
                          style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Canaan.ink),
                        ),
                        const SizedBox(height: 10),
                        if (_visible.isEmpty)
                          const AdminEmpty(
                            icon: Icons.task_outlined,
                            title: 'No tasks found.',
                            subtitle:
                                'Tap + Add Teacher Task to assign the first one.',
                          ),
                        for (final a in _visible) _taskCard(a),
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _statsGrid() {
    final cards = [
      StatCard(
          label: 'Total Tasks',
          value: '${_all.length}',
          icon: Icons.task_rounded,
          color: Canaan.violet),
      StatCard(
          label: 'Completed',
          value: '${_count(TaskService.statusCompleted)}',
          icon: Icons.check_circle_rounded,
          color: Canaan.teal),
      StatCard(
          label: 'Working',
          value: '${_count(TaskService.statusWorking)}',
          icon: Icons.hourglass_top_rounded,
          color: Canaan.warning),
      StatCard(
          label: 'Not Completed',
          value: '${_count(TaskService.statusNotCompleted)}',
          icon: Icons.radio_button_unchecked_rounded,
          color: Canaan.danger),
      StatCard(
          label: 'Overdue',
          value: '$_overdue',
          icon: Icons.warning_amber_rounded,
          color: Canaan.danger),
    ];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 132,
      ),
      itemCount: cards.length,
      itemBuilder: (_, i) => cards[i],
    );
  }

  Widget _filters() {
    return AdminCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          AdminSearchBar(
            controller: _searchController,
            hint: 'Search title, teacher…',
            onChanged: (v) => setState(() => _search = v),
            onClear: _search.isNotEmpty
                ? () {
                    _searchController.clear();
                    setState(() => _search = '');
                  }
                : null,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                  child: _dropDown(
                value: _teacherFilter,
                hint: 'Teacher',
                items: [
                  const DropdownMenuItem(
                      value: 'all', child: Text('All Teachers')),
                  for (final t in _teachers)
                    DropdownMenuItem(
                      value: (t['id'] ?? '').toString(),
                      child: Text(
                        (t['full_name'] ?? '').toString(),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) =>
                    setState(() => _teacherFilter = v ?? 'all'),
              )),
              const SizedBox(width: 8),
              Expanded(
                  child: _dropDown(
                value: _sectionFilter,
                hint: 'Section',
                items: const [
                  DropdownMenuItem(
                      value: 'all', child: Text('All Sections')),
                  DropdownMenuItem(
                      value: 'sub-junior', child: Text('Sub Junior')),
                  DropdownMenuItem(
                      value: 'junior', child: Text('Junior')),
                  DropdownMenuItem(
                      value: 'senior', child: Text('Senior')),
                ],
                onChanged: (v) =>
                    setState(() => _sectionFilter = v ?? 'all'),
              )),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                  child: _dropDown(
                value: _statusFilter,
                hint: 'Status',
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('All')),
                  DropdownMenuItem(
                      value: TaskService.statusNotCompleted,
                      child: Text('Not Completed')),
                  DropdownMenuItem(
                      value: TaskService.statusWorking,
                      child: Text('Working')),
                  DropdownMenuItem(
                      value: TaskService.statusCompleted,
                      child: Text('Completed')),
                  DropdownMenuItem(
                      value: 'overdue', child: Text('Overdue')),
                ],
                onChanged: (v) =>
                    setState(() => _statusFilter = v ?? 'all'),
              )),
              const SizedBox(width: 8),
              Expanded(
                  child: _dropDown(
                value: _typeOptions.contains(_typeFilter)
                    ? _typeFilter
                    : 'all',
                hint: 'Type',
                items: [
                  const DropdownMenuItem(
                      value: 'all', child: Text('All Types')),
                  for (final t in _typeOptions.skip(1))
                    DropdownMenuItem(value: t, child: Text(t)),
                ],
                onChanged: (v) =>
                    setState(() => _typeFilter = v ?? 'all'),
              )),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dropDown({
    required String value,
    required String hint,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      items: items,
      onChanged: onChanged,
      isExpanded: true,
      style:
          GoogleFonts.poppins(fontSize: 12.5, color: Canaan.ink),
      dropdownColor: Colors.white,
      decoration: adminFieldDecoration(),
    );
  }

  Widget _taskCard(TaskAssignment a) {
    final color =
        TaskService.statusColor(a.status, overdue: a.overdue);
    final statusText = a.overdue
        ? 'Overdue'
        : TaskService.statusLabel(a.status);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AdminCard(
        onTap: () => _viewDetails(a),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(TaskService.typeIcon(a.taskType),
                        color: color, size: 20),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(a.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Canaan.ink)),
                        Text(
                          'Teacher: ${a.teacherName.isEmpty ? '—' : a.teacherName} · ${TaskService.prettySection(a.section)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: Canaan.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StatusPill(text: statusText, color: color),
                  StatusPill(
                      text: 'Due: ${TaskService.prettyDate(a.dueDate)}',
                      color: Canaan.muted),
                  StatusPill(
                      text: TaskService.dueLabel(a.dueDate),
                      color: a.overdue
                          ? Canaan.danger
                          : a.dueSoon
                              ? Canaan.warning
                              : Canaan.muted),
                ],
              ),
              if (a.isCompleted && a.completedAt.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Completed: ${TaskService.prettyDate(a.completedAt)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                      fontSize: 12, color: Canaan.teal),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  MiniAction(
                    label: 'View',
                    icon: Icons.visibility_rounded,
                    color: Canaan.royal,
                    onTap: () => _viewDetails(a),
                  ),
                  MiniAction(
                    label: 'Edit',
                    icon: Icons.edit_rounded,
                    color: Canaan.violet,
                    onTap: () => _openForm(existing: a),
                  ),
                  MiniAction(
                    label: 'Delete',
                    icon: Icons.delete_rounded,
                    color: Canaan.danger,
                    onTap: () => _confirmDelete(a),
                  ),
                ],
              ),
            ]),
      ),
    );
  }
}

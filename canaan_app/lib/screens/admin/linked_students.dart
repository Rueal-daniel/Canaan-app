import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/auth_service.dart';
import '../../services/language_service.dart';
import '../../services/linked_student_service.dart';
import '../../services/session_service.dart';
import '../../widgets/admin_premium.dart';
import '../../widgets/animations.dart';

/// Admin → Students → Linked Students.
///
/// Admin-only family linking: search students (name / Student ID /
/// username), select several, save them as one linked group. Students can
/// never create links themselves — the link becomes active only after the
/// Admin saves it here.
class LinkedStudentsPage extends StatefulWidget {
  const LinkedStudentsPage({super.key});

  @override
  State<LinkedStudentsPage> createState() => _LinkedStudentsPageState();
}

class _LinkedStudentsPageState extends State<LinkedStudentsPage> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  List<Map<String, dynamic>> _groups = [];
  final Map<String, List<Map<String, dynamic>>> _membersByGroup = {};
  bool _isLoading = true;
  String? _loadError;
  String _adminId = '';
  StreamSubscription? _groupSub;
  StreamSubscription? _memberSub;

  @override
  void initState() {
    super.initState();
    _init();
    _watchRealtime();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    _groupSub?.cancel();
    _memberSub?.cancel();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final session = await SessionService.getSession();
      if (session != null && session.role == UserRole.admin.name) {
        _adminId = session.userId;
      }
    } catch (_) {}
    await _load();
  }

  void _watchRealtime() {
    try {
      _groupSub = Supabase.instance.client
          .from(LinkedStudentService.groupsTable)
          .stream(primaryKey: ['id']).listen((_) {
        if (mounted) _load(silent: true);
      });
    } catch (_) {}
    try {
      _memberSub = Supabase.instance.client
          .from(LinkedStudentService.membersTable)
          .stream(primaryKey: ['id']).listen((_) {
        if (mounted) _load(silent: true);
      });
    } catch (_) {}
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }
    try {
      final groups = await LinkedStudentService.fetchGroups();
      final members = <String, List<Map<String, dynamic>>>{};
      for (final g in groups) {
        final gid = (g['id'] ?? '').toString();
        if (gid.isEmpty) continue;
        members[gid] = await LinkedStudentService.fetchGroupMembers(gid);
      }
      if (!mounted) return;
      setState(() {
        _groups = groups;
        _membersByGroup
          ..clear()
          ..addAll(members);
        _isLoading = false;
        _loadError = null;
      });
    } catch (e) {
      if (mounted && !silent) {
        setState(() {
          _isLoading = false;
          _loadError =
              'Could not load linked groups. Run supabase/student_links.sql once, then retry. ($e)';
        });
      }
    }
  }

  void _snack(String message, Color color) {
    adminSnack(context, message, color);
  }

  Future<void> _openEditor({Map<String, dynamic>? group}) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _GroupEditorSheet(
        group: group,
        adminId: _adminId,
        initialMembers: group == null
            ? const []
            : List<Map<String, dynamic>>.from(
                _membersByGroup[(group['id'] ?? '').toString()] ?? const []),
      ),
    );
    if (changed == true && mounted) _load(silent: true);
  }

  Future<void> _confirmDelete(Map<String, dynamic> group) async {
    final name = (group['group_name'] ?? 'Family Group').toString();
    final yes = await showAdminConfirm(
      context,
      title: 'Delete Linked Group?',
      message:
          'Remove "$name" and unlink its students? Student accounts are kept — only the link is deleted.',
      confirmLabel: 'Delete',
      danger: true,
    );
    if (yes != true) return;
    final ok = await LinkedStudentService.deleteGroup(
        (group['id'] ?? '').toString());
    if (!mounted) return;
    if (ok) {
      _snack('Linked group deleted.', Canaan.teal);
      _load(silent: true);
    } else {
      _snack('Could not delete. Please try again.', Canaan.danger);
    }
  }

  Future<void> _removeMember(
      Map<String, dynamic> group, Map<String, dynamic> student) async {
    final ok = await LinkedStudentService.removeMember(
      groupId: (group['id'] ?? '').toString(),
      studentId: (student['id'] ?? '').toString(),
    );
    if (!mounted) return;
    if (ok) {
      _snack('Student removed from group.', Canaan.teal);
      _load(silent: true);
    } else {
      _snack('Could not remove. Please try again.', Canaan.danger);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar('Linked Students'),
      body: LangBuilder(
        builder: (_) => RefreshIndicator(
          onRefresh: () => _load(),
          color: Canaan.royal,
          child: _isLoading
              ? const AdminLoading()
              : SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _headerCard(),
                      const SizedBox(height: 16),
                      AdminPrimaryButton(
                        label: '+ Add New Linked Group',
                        onPressed: () => _openEditor(),
                        color: Canaan.teal,
                        icon: Icons.group_add_rounded,
                      ),
                      const SizedBox(height: 20),
                      if (_loadError != null)
                        AdminErrorState(
                          message: _loadError ?? '',
                          onRetry: () => _load(),
                        ),
                      if (_loadError == null)
                        SectionTitle(
                          'Linked Student Groups (${_groups.length})',
                          accent: Canaan.teal,
                        ),
                      const SizedBox(height: 12),
                      if (_loadError == null) _groupList(),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _headerCard() {
    return FadeInSlide(
      index: 0,
      child: const AdminHeader(
        icon: Icons.family_restroom_rounded,
        title: 'Linked Students',
        subtitle:
            'Link siblings into one family group so they can switch dashboards without logging out.',
        accent: Canaan.teal,
      ),
    );
  }

  Widget _groupList() {
    if (_groups.isEmpty) {
      return const AdminEmpty(
        icon: Icons.group_outlined,
        title: 'No linked groups yet.',
        subtitle: 'Tap "Add New Linked Group" to link siblings together.',
      );
    }
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _groups.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) => _groupCard(_groups[i], i),
    );
  }

  Widget _groupCard(Map<String, dynamic> group, int index) {
    final gid = (group['id'] ?? '').toString();
    final members = _membersByGroup[gid] ?? const [];
    return FadeInSlide(
      index: index,
      child: AdminCard(
        padding: const EdgeInsets.all(16),
        radius: 18,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Canaan.teal.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.family_restroom_rounded,
                    color: Canaan.teal, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text((group['group_name'] ?? 'Family Group').toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Canaan.semi(16, color: Canaan.ink)),
                      Text('${members.length} student${members.length == 1 ? '' : 's'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Canaan.meta(12.5)),
                    ]),
              ),
            ]),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                MiniAction(
                  label: 'Edit',
                  icon: Icons.edit_rounded,
                  color: Canaan.royal,
                  onTap: () => _openEditor(group: group),
                ),
                MiniAction(
                  label: 'Delete',
                  icon: Icons.delete_rounded,
                  color: Canaan.danger,
                  onTap: () => _confirmDelete(group),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1, color: Canaan.border),
            const SizedBox(height: 12),
            if (members.isEmpty)
              Text('No students in this group yet.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Canaan.text(13, color: Canaan.muted)),
            for (final m in members) _memberTile(group, m),
          ],
        ),
      ),
    );
  }

  Widget _memberTile(
      Map<String, dynamic> group, Map<String, dynamic> student) {
    final photo = LinkedStudentService.photoUrlOf(student);
    final suspended =
        (student['status'] ?? '').toString().trim().toLowerCase() ==
            'suspended';
    final name = (student['full_name'] ?? '').toString();
    final section = LinkedStudentService.prettySection(
        (student['section'] ?? '').toString());
    final sid = (student['student_id_number'] ?? '').toString();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Canaan.border),
      ),
      child: Row(children: [
        PersonAvatar(name: name, photoUrl: photo, color: Canaan.royal, radius: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Canaan.semi(14, color: Canaan.ink)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    StatusPill(text: section, color: Canaan.royal),
                    if (sid.trim().isNotEmpty)
                      StatusPill(text: sid, color: Canaan.muted),
                    if (suspended)
                      const StatusPill(text: 'Suspended', color: Canaan.danger),
                  ],
                ),
              ]),
        ),
        const SizedBox(width: 8),
        MiniAction(
          label: 'Remove',
          icon: Icons.person_remove_rounded,
          color: Canaan.danger,
          onTap: () => _removeMember(group, student),
        ),
      ]),
    );
  }
}

/// Bottom sheet: create or edit one linked group.
///
/// Search (name / Student ID / username) → tick students → Save. The link
/// becomes active only after Save completes.
class _GroupEditorSheet extends StatefulWidget {
  final Map<String, dynamic>? group;
  final String adminId;
  final List<Map<String, dynamic>> initialMembers;
  const _GroupEditorSheet({
    required this.adminId,
    this.group,
    this.initialMembers = const [],
  });

  @override
  State<_GroupEditorSheet> createState() => _GroupEditorSheetState();
}

class _GroupEditorSheetState extends State<_GroupEditorSheet> {
  final _nameController = TextEditingController();
  final _searchController = TextEditingController();
  Timer? _debounce;

  List<Map<String, dynamic>> _results = [];
  final Map<String, Map<String, dynamic>> _selected = {};
  bool _isSearching = false;
  bool _isSaving = false;

  bool get _isEdit => widget.group != null;

  @override
  void initState() {
    super.initState();
    _nameController.text =
        (widget.group?['group_name'] ?? '').toString();
    for (final m in widget.initialMembers) {
      final id = (m['id'] ?? '').toString();
      if (id.isNotEmpty) _selected[id] = Map<String, dynamic>.from(m);
    }
    _search('');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(v));
  }

  Future<void> _search(String query) async {
    setState(() => _isSearching = true);
    final rows = await LinkedStudentService.searchStudents(query);
    if (!mounted) return;
    setState(() {
      _results = rows;
      _isSearching = false;
    });
  }

  void _toggle(Map<String, dynamic> student) {
    final id = (student['id'] ?? '').toString();
    if (id.isEmpty) return;
    setState(() {
      if (_selected.containsKey(id)) {
        _selected.remove(id);
      } else {
        _selected[id] = Map<String, dynamic>.from(student);
      }
    });
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (_selected.length < 2) {
      adminSnack(context, 'Select at least 2 students to link.', Canaan.warning);
      return;
    }
    setState(() => _isSaving = true);
    try {
      bool ok;
      if (_isEdit) {
        final gid = (widget.group!['id'] ?? '').toString();
        final renamed = await LinkedStudentService.renameGroup(
            groupId: gid, groupName: _nameController.text);
        final members = await LinkedStudentService.setGroupMembers(
            groupId: gid, studentIds: _selected.keys.toList());
        ok = renamed && members;
      } else {
        final gid = await LinkedStudentService.createGroup(
          groupName: _nameController.text,
          studentIds: _selected.keys.toList(),
          adminId: widget.adminId,
        );
        ok = gid.isNotEmpty;
      }
      if (!mounted) return;
      if (ok) {
        Navigator.pop(context, true);
        adminSnack(
          context,
          _isEdit
              ? 'Linked group updated.'
              : 'Linked group created. Switching is now active.',
          Canaan.teal,
        );
      } else {
        adminSnack(context, 'Could not save. Please try again.', Canaan.danger);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (ctx, scrollController) => Container(
        decoration: const BoxDecoration(
          color: Canaan.bg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Canaan.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: Text(
                    _isEdit
                        ? 'Edit Linked Group'
                        : 'Create Linked Group',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Canaan.title(18)),
              ),
              const SizedBox(width: 8),
              StatusPill(text: '${_selected.length} selected', color: Canaan.teal),
            ]),
            const SizedBox(height: 14),
            TextField(
              controller: _nameController,
              style: Canaan.text(14, color: Canaan.ink),
              decoration: adminFieldDecoration(
                hint: 'Group name (e.g. Sharma Family)',
                prefixIcon: const Icon(Icons.group_rounded,
                    color: Canaan.teal),
              ),
            ),
            const SizedBox(height: 10),
            AdminSearchBar(
              controller: _searchController,
              hint: 'Search name, Student ID or username...',
              onChanged: _onSearchChanged,
              onClear: () {
                _searchController.clear();
                _search('');
              },
            ),
            if (_selected.isNotEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _selected.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final s =
                        _selected.values.elementAt(i);
                    final label = ((s['full_name'] ?? '') as String)
                                .trim()
                                .isEmpty
                        ? (s['username'] ?? '').toString()
                        : (s['full_name'] ?? '').toString();
                    return Container(
                      padding: const EdgeInsets.only(
                          left: 10, right: 6, top: 6, bottom: 6),
                      decoration: BoxDecoration(
                        color: Canaan.teal,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Canaan.semi(12, color: Colors.white)),
                            const SizedBox(width: 4),
                            GestureDetector(
                              onTap: () => _toggle(s),
                              child: const Icon(
                                  Icons.cancel_rounded,
                                  size: 18,
                                  color: Colors.white),
                            ),
                          ]),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 10),
            Expanded(
              child: _isSearching
                  ? const AdminLoading(topPadding: 24)
                  : _results.isEmpty
                      ? const AdminEmpty(
                          icon: Icons.search_off_rounded,
                          title: 'No students found.',
                        )
                      : ListView.separated(
                          controller: scrollController,
                          itemCount: _results.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 8),
                          itemBuilder: (_, i) =>
                              _resultTile(_results[i]),
                        ),
            ),
            const SizedBox(height: 12),
            AdminPrimaryButton(
              label: _isEdit
                  ? 'Save Changes'
                  : 'Create Link (${_selected.length})',
              onPressed: _isSaving ? null : _save,
              loading: _isSaving,
              color: Canaan.teal,
              icon: Icons.link_rounded,
            ),
          ],
        ),
      ),
    );
  }

  Widget _resultTile(Map<String, dynamic> student) {
    final id = (student['id'] ?? '').toString();
    final checked = _selected.containsKey(id);
    final photo = LinkedStudentService.photoUrlOf(student);
    final name = (student['full_name'] ?? '').toString();
    final username = (student['username'] ?? '').toString();
    final sid = (student['student_id_number'] ?? '').toString();
    final section = LinkedStudentService.prettySection((student['section'] ?? '').toString());
    return GestureDetector(
      onTap: () => _toggle(student),
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: checked
              ? Canaan.teal.withValues(alpha: 0.08)
              : Canaan.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: checked
                  ? Canaan.teal
                  : Canaan.border,
              width: checked ? 1.5 : 1),
        ),
        child: Row(children: [
          Checkbox(
            value: checked,
            onChanged: (_) => _toggle(student),
            activeColor: Canaan.teal,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6)),
          ),
          PersonAvatar(name: name, photoUrl: photo, color: Canaan.royal, radius: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Canaan.semi(14, color: Canaan.ink)),
                  const SizedBox(height: 2),
                  Text(
                      '@$username'
                      '${sid.trim().isNotEmpty ? '  •  $sid' : ''}'
                      '  •  $section',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Canaan.meta(11.5)),
                ]),
          ),
        ]),
      ),
    );
  }
}

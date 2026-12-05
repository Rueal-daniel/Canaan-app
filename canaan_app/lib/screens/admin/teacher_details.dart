import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/language_service.dart';
import '../../widgets/admin_premium.dart';
import '../../widgets/call_confirmation_popup.dart';

/// Admin → Teachers → Teacher Details.
///
/// Section tabs (Sub Junior / Junior / Senior) loaded live from the
/// `teachers` table, with view sheet + edit dialog + delete.
class TeacherDetails extends StatefulWidget {
  const TeacherDetails({super.key});

  @override
  State<TeacherDetails> createState() => _TeacherDetailsState();
}

class _TeacherDetailsState extends State<TeacherDetails>
    with SingleTickerProviderStateMixin {
  final _client = Supabase.instance.client;
  late TabController _tabController;
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> _allTeachers = [];
  String _searchQuery = '';
  bool _isLoading = true;
  bool _loadFailed = false;
  int _lastTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_onTabChanged);
    _fetchTeachers();
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    if (_tabController.index == _lastTabIndex) return;
    _lastTabIndex = _tabController.index;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchTeachers() async {
    setState(() => _isLoading = true);
    try {
      final data = await _client
          .from('teachers')
          .select('*')
          .order('full_name');
      if (mounted) {
        setState(() {
          _allTeachers = List<Map<String, dynamic>>.from(data);
          _isLoading = false;
          _loadFailed = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadFailed = true;
        });
      }
    }
  }

    static const _sections = ['sub-junior', 'junior', 'senior'];

  /// Normalized section match so empty/unset sections appear in every tab.
  List<Map<String, dynamic>> _filterBySection(String section) {
    final q = _searchQuery.toLowerCase();
    final want = section;
    return _allTeachers.where((t) {
      final sec = (t['section'] ?? '').toString().trim().toLowerCase();
      // Include teachers with no assigned section in every tab.
      if (sec.isNotEmpty && sec != want) {
        return false;
      }
      if (q.isEmpty) return true;
      final name = (t['full_name'] ?? '').toString().toLowerCase();
      final email = (t['email'] ?? '').toString().toLowerCase();
      final username = (t['username'] ?? '').toString().toLowerCase();
      return name.contains(q) || email.contains(q) || username.contains(q);
    }).toList();
  }

  void _snack(String message, Color color) {
    adminSnack(context, message, color);
  }

  void _showDetails(Map<String, dynamic> t) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.7,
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
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                AdminCard(
                  child: Column(
                    children: [
                      PersonAvatar(
                        name: (t['full_name'] ?? '').toString(),
                        radius: 36,
                        color: Canaan.royal,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        (t['full_name'] ?? '').toString(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: Canaan.title(20),
                      ),
                      const SizedBox(height: 6),
                      Center(child: _sectionBadge((t['section'] ?? '').toString())),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                SectionTitle(tr('lbl_teacher_details')),
                const SizedBox(height: 10),
                AdminCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Column(
                    children: [
                      _detailRow(tr('lbl_email'), (t['email'] ?? '').toString()),
                      _phoneRow(tr('lbl_phone'), (t['phone'] ?? '').toString()),
                      _detailRow(tr('lbl_age'), '${t['age'] ?? ''}'),
                      _detailRow(tr('lbl_username'), (t['username'] ?? '').toString()),
                      _detailRow(tr('lbl_status'), (t['status'] ?? 'active').toString()),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: Canaan.meta(13)),
          ),
          Expanded(
            child: Text(value, style: Canaan.semi(13)),
          ),
        ],
      ),
    );
  }

  /// Clickable phone-number row. Tapping the value opens the call
  /// confirmation popup; empty numbers are shown as plain text.
  Widget _phoneRow(String label, String value) {
    final hasNumber = value.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: Canaan.meta(13)),
          ),
          Expanded(
            child: hasNumber
                ? InkWell(
                    onTap: () =>
                        showCallConfirmationPopup(context, phoneNumber: value),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.phone_rounded,
                              size: 16, color: Canaan.royal),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(value,
                                style: Canaan.semi(13,
                                    color: Canaan.royal),
                                overflow: TextOverflow.ellipsis),
                          ),
                        ],
                      ),
                    ),
                  )
                : Text(value, style: Canaan.semi(13)),
          ),
        ],
      ),
    );
  }

  void _editDialog(Map<String, dynamic> t) {
    final name = TextEditingController(text: (t['full_name'] ?? '').toString());
    final email = TextEditingController(text: (t['email'] ?? '').toString());
    final phone = TextEditingController(text: (t['phone'] ?? '').toString());
    final age = TextEditingController(text: '${t['age'] ?? ''}');
    final username =
        TextEditingController(text: (t['username'] ?? '').toString());
    final password = TextEditingController();
    String section = (t['section'] ?? 'sub-junior').toString();
    final formKey = GlobalKey<FormState>();
    bool saving = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: Colors.white,
          title: Text(tr('lbl_edit_teacher'),
              style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700, fontSize: 17)),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  fieldLabel(tr('frm_full_name')),
                  _editField(name, tr('frm_full_name')),
                  const SizedBox(height: 10),
                  fieldLabel(tr('lbl_email')),
                  _editField(email, tr('lbl_email')),
                  const SizedBox(height: 10),
                  fieldLabel(tr('frm_mobile_number')),
                  _editField(phone, tr('frm_mobile_number')),
                  const SizedBox(height: 10),
                  fieldLabel(tr('frm_age')),
                  _editField(age, tr('frm_age'),
                      keyboardType: TextInputType.number),
                  const SizedBox(height: 10),
                  fieldLabel(tr('frm_section')),
                  DropdownButtonFormField<String>(
                    initialValue: ['sub-junior', 'junior', 'senior']
                            .contains(section)
                        ? section
                        : 'sub-junior',
                    decoration: adminFieldDecoration(label: tr('frm_section')),
                    style: Canaan.text(14),
                    dropdownColor: Colors.white,
                    items: const [
                      DropdownMenuItem(
                          value: 'sub-junior', child: Text('Sub Junior')),
                      DropdownMenuItem(
                          value: 'junior', child: Text('Junior')),
                      DropdownMenuItem(
                          value: 'senior', child: Text('Senior')),
                    ],
                    onChanged: (v) =>
                        setDialogState(() => section = v ?? section),
                  ),
                  const SizedBox(height: 10),
                  fieldLabel(tr('frm_username')),
                  _editField(username, tr('frm_username')),
                  const SizedBox(height: 10),
                  fieldLabel(tr('frm_new_password')),
                  _editField(password,
                      tr('frm_new_password')),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: Text(tr('c_cancel'),
                  style: GoogleFonts.poppins(color: Canaan.muted)),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() => saving = true);
                      try {
                        final payload = <String, dynamic>{
                          'full_name': name.text.trim(),
                          'email': email.text.trim(),
                          'phone': phone.text.trim(),
                          'age':
                              int.tryParse(age.text.trim()) ?? t['age'] ?? 0,
                          'section': section,
                          'username': username.text.trim(),
                        };
                        if (password.text.trim().isNotEmpty) {
                          payload['password'] = password.text.trim();
                        }
                        await _client
                            .from('teachers')
                            .update(payload)
                            .eq('id', t['id']);
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        await _fetchTeachers();
                        _snack(tr('lbl_teacher_updated'), Canaan.teal);
                      } catch (e) {
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        _snack(tr('lbl_could_not_update_teacher'),
                            Canaan.danger);
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: Canaan.royal,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              child: saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2.5))
                  : Text(tr('c_save'),
                      style:
                          GoogleFonts.poppins(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _editField(TextEditingController controller, String label,
      {TextInputType keyboardType = TextInputType.text}) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      style: Canaan.text(14),
      decoration: adminFieldDecoration(label: label),
      validator: label.startsWith(tr('frm_new_password').split(' ').first)
          ? null
          : (v) => v == null || v.trim().isEmpty ? tr('c_required') : null,
    );
  }

  void _confirmDelete(Map<String, dynamic> t) async {
    final name = (t['full_name'] ?? '').toString();
    final yes = await showAdminConfirm(
      context,
      title: tr('del_teacher_title'),
      message: trp('del_confirm_msg', {'name': name}),
      confirmLabel: tr('c_delete'),
      danger: true,
    );
    if (yes != true) return;
    try {
      await _client.from('teachers').delete().eq('id', t['id']);
      if (!mounted) return;
      _snack('$name ${tr('lbl_teacher_deleted')}', Canaan.danger);
      _fetchTeachers();
    } catch (e) {
      if (!mounted) return;
      _snack('Error deleting teacher', Canaan.danger);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar(
        tr('lbl_teacher_details'),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle:
              GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13),
          tabs: const [
            Tab(text: 'Sub Junior'),
            Tab(text: 'Junior'),
            Tab(text: 'Senior'),
          ],
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: AdminSearchBar(
              controller: _searchController,
              hint: tr('search_teachers'),
              onChanged: (v) => setState(() => _searchQuery = v),
              onClear: _searchQuery.isNotEmpty
                  ? () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    }
                  : null,
            ),
          ),
          Expanded(
            child: _isLoading
                ? const AdminLoading()
                : _loadFailed && _allTeachers.isEmpty
                    ? SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: AdminErrorState(
                          message: tr('lbl_could_not_load_teachers'),
                          onRetry: _fetchTeachers,
                        ),
                      )
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _teacherList(_filterBySection(_sections[0])),
                          _teacherList(_filterBySection(_sections[1])),
                          _teacherList(_filterBySection(_sections[2])),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _teacherList(List<Map<String, dynamic>> teachers) {
    if (teachers.isEmpty) {
      return SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: AdminEmpty(
          icon: Icons.co_present_rounded,
          title: tr('lbl_no_teachers_found'),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      itemCount: teachers.length,
      itemBuilder: (context, index) {
        final t = teachers[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: PersonTile(
            name: (t['full_name'] ?? '').toString(),
            avatarColor: Canaan.royal,
            meta: [tileMeta((t['username'] ?? '').toString())],
            pills: [_sectionBadge((t['section'] ?? '').toString())],
            onTap: () => _showDetails(t),
            trailing: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: Wrap(
                spacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.visibility_rounded,
                        color: Canaan.muted, size: 20),
                    tooltip: tr('c_view_details'),
                    onPressed: () => _showDetails(t),
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit_rounded,
                        color: Canaan.royal, size: 20),
                    tooltip: tr('c_edit'),
                    onPressed: () => _editDialog(t),
                  ),
                  IconButton(
                    icon:
                        const Icon(Icons.delete_rounded, color: Canaan.danger, size: 20),
                    tooltip: tr('c_delete'),
                    onPressed: () => _confirmDelete(t),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _sectionBadge(String section) {
    Color color;
    String label;
    switch (section) {
      case 'sub-junior':
        color = Canaan.purple;
        label = tr('sec_sub_jr');
        break;
      case 'junior':
        color = Canaan.royal;
        label = tr('sec_jun_short');
        break;
      case 'senior':
        color = Canaan.teal;
        label = tr('sec_sen_short');
        break;
      default:
        color = Canaan.muted;
        label = section;
    }
    return StatusPill(text: label, color: color);
  }
}

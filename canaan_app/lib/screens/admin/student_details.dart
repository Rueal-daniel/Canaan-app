import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/language_service.dart';
import '../../widgets/admin_premium.dart';
import '../../widgets/call_confirmation_popup.dart';
import 'edit_student.dart';

class StudentDetails extends StatefulWidget {
  final String? lockedSection;
  final bool readOnly;
  const StudentDetails({super.key, this.lockedSection, this.readOnly = false});

  @override
  State<StudentDetails> createState() => _StudentDetailsState();
}

class _StudentDetailsState extends State<StudentDetails>
    with SingleTickerProviderStateMixin {
  final _client = Supabase.instance.client;
  late TabController _tabController;
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> _allStudents = [];
  String _searchQuery = '';
  bool _isLoading = true;
  bool _loadFailed = false;
  int _lastTabIndex = 0;

  static const _sections = ['sub-junior', 'junior', 'senior'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: widget.lockedSection != null ? 1 : 3,
      vsync: this,
    );
    _tabController.addListener(_onTabChanged);
    _fetchStudents();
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

  Future<void> _fetchStudents() async {
    setState(() => _isLoading = true);
    try {
      final data = await _client.from('students').select('*').order('full_name');
      if (mounted) {
        setState(() {
          _allStudents = List<Map<String, dynamic>>.from(data);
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

  List<Map<String, dynamic>> _filterBySection(String section) {
    final q = _searchQuery.toLowerCase();
    final want = section;
    return _allStudents.where((s) {
      final sec = (s['section'] ?? '').toString().trim().toLowerCase();
      if (sec.isNotEmpty && sec != want) {
        return false;
      }
      if (q.isEmpty) return true;
      final name = (s['full_name'] ?? '').toString().toLowerCase();
      final email = (s['email'] ?? '').toString().toLowerCase();
      final phone = (s['phone'] ?? '').toString().toLowerCase();
      final username = (s['username'] ?? '').toString().toLowerCase();
      return name.contains(q) ||
          email.contains(q) ||
          phone.contains(q) ||
          username.contains(q);
    }).toList();
  }

  void _showStudentDetails(Map<String, dynamic> s) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.85,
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
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                AdminCard(
                  child: Column(
                    children: [
                      PersonAvatar(
                        name: (s['full_name'] ?? '').toString(),
                        photoUrl: s['photo_url'] != null &&
                                (s['photo_url'] as String).isNotEmpty
                            ? 'https://pjytoxyddfrsrkzappbb.supabase.co/storage/v1/object/public/student-photos/${s['photo_url']}'
                            : '',
                        radius: 36,
                        color: Canaan.royal,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        s['full_name'] ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: Canaan.title(20),
                      ),
                      const SizedBox(height: 6),
                      Center(child: _sectionBadge(s['section'] ?? '')),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                SectionTitle(tr('lbl_student_details')),
                const SizedBox(height: 10),
                AdminCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Column(
                    children: [
                      _detailRow(tr('lbl_email'), s['email'] ?? ''),
                      _phoneRow(tr('lbl_phone'), s['phone'] ?? ''),
                      _detailRow(tr('lbl_age'), '${s['age'] ?? ''}'),
                      _detailRow(tr('lbl_username'), s['username'] ?? ''),
                      _detailRow(tr('lbl_status'), s['status'] ?? 'active'),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                SectionTitle(tr('lbl_parent_info')),
                const SizedBox(height: 10),
                AdminCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Column(
                    children: [
                      _detailRow(tr('lbl_father_name'), s['father_name'] ?? ''),
                      _phoneRow(tr('lbl_father_phone'), s['father_phone'] ?? ''),
                      _detailRow(tr('lbl_mother_name'), s['mother_name'] ?? ''),
                      _phoneRow(tr('lbl_mother_phone'), s['mother_phone'] ?? ''),
                      _phoneRow(tr('lbl_guardian_phone'), s['guardian_phone'] ?? ''),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                SectionTitle(tr('lbl_other_details')),
                const SizedBox(height: 10),
                AdminCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Column(
                    children: [
                      _detailRow(tr('lbl_teacher'), s['teacher_name'] ?? ''),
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

  void _deleteStudent(Map<String, dynamic> student) async {
    final yes = await showAdminConfirm(
      context,
      title: tr('del_student_title'),
      message: trp('del_confirm_msg', {'name': student['full_name'] ?? ''}),
      confirmLabel: tr('c_delete'),
      danger: true,
    );
    if (yes != true) return;
    try {
      await _client.from('students').delete().eq('id', student['id']);
      if (!mounted) return;
      adminSnack(context, '${student['full_name']} ${tr('lbl_student_deleted')}', Canaan.danger);
      _fetchStudents();
    } catch (e) {
      if (!mounted) return;
      adminSnack(context, tr('lbl_error_deleting_student'), Canaan.danger);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLocked = widget.lockedSection != null && widget.lockedSection!.isNotEmpty;
    final lockedLabel = _prettySection(widget.lockedSection);

    return Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar(
        isLocked ? '$lockedLabel ${tr('dash_students')}' : tr('lbl_student_details'),
        bottom: isLocked
            ? null
            : TabBar(
                controller: _tabController,
                indicatorColor: Colors.white,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                labelStyle:
                    GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13),
                tabs: [
                  Tab(text: tr('sec_sub_full')),
                  Tab(text: tr('sec_jun_full')),
                  Tab(text: tr('sec_sen_full')),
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
              hint: isLocked ? trp('search_student_name', {}) : tr('search_students'),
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
                : _loadFailed && _allStudents.isEmpty
                    ? SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: AdminErrorState(
                          message: tr('lbl_could_not_load_students'),
                          onRetry: _fetchStudents,
                        ),
                      )
                    : isLocked
                        ? _buildStudentList(_filterBySection(widget.lockedSection!))
                        : TabBarView(
                            controller: _tabController,
                            children: [
                              _buildStudentList(_filterBySection(_sections[0])),
                              _buildStudentList(_filterBySection(_sections[1])),
                              _buildStudentList(_filterBySection(_sections[2])),
                            ],
                          ),
          ),
        ],
      ),
    );
  }

  String _prettySection(String? section) {
    if (section == null || section.isEmpty) return '';
    if (section == 'sub-junior') return tr('sec_sub_full');
    return section[0].toUpperCase() + section.substring(1);
  }

  Widget _buildStudentList(List<Map<String, dynamic>> students) {
    if (students.isEmpty) {
      return SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: AdminEmpty(
          icon: Icons.school_rounded,
          title: tr('lbl_no_students_found'),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      itemCount: students.length,
      itemBuilder: (context, index) {
        final s = students[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: PersonTile(
            name: (s['full_name'] ?? '').toString(),
            photoUrl: s['photo_url'] != null &&
                    (s['photo_url'] as String).isNotEmpty
                ? 'https://pjytoxyddfrsrkzappbb.supabase.co/storage/v1/object/public/student-photos/${s['photo_url']}'
                : '',
            avatarColor: Canaan.royal,
            meta: [tileMeta((s['username'] ?? '').toString())],
            pills: [_sectionBadge((s['section'] ?? '').toString())],
            onTap: () => _showStudentDetails(s),
            trailing: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!widget.readOnly) ...[
                    IconButton(
                      icon: const Icon(Icons.edit_rounded,
                          color: Canaan.royal, size: 20),
                      tooltip: tr('c_edit'),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => EditStudent(student: s),
                          ),
                        );
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_rounded,
                          color: Canaan.danger, size: 20),
                      tooltip: tr('c_delete'),
                      onPressed: () => _deleteStudent(s),
                    ),
                  ],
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
        label = section.isEmpty ? '—' : section;
    }
    return StatusPill(text: label, color: color);
  }
}

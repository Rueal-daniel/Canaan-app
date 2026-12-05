import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/auth_service.dart';
import '../../services/notice_service.dart';
import '../../services/notification_service.dart';
import '../../services/session_service.dart';
import '../../services/language_service.dart';
import '../../widgets/admin_premium.dart';
import '../../widgets/animations.dart';
import '../../widgets/notice_rich_text.dart';

/// Admin → Management → Notice Board.
///
/// Creates and publishes formatted notices to the existing
/// `notices` table with realtime delivery to teachers/students.
class AdminNoticeBoardPage extends StatefulWidget {
  final String adminName;
  const AdminNoticeBoardPage({super.key, this.adminName = ''});

  @override
  State<AdminNoticeBoardPage> createState() => _AdminNoticeBoardPageState();
}

class _AdminNoticeBoardPageState extends State<AdminNoticeBoardPage> {
  final _client = Supabase.instance.client;
  final _formKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();
  final _titleController = TextEditingController();

  String _html = '';
  int _composerKey = 0;
  String _audience = NoticeService.audienceAll;

  bool _showForm = false;
  bool _isPublishing = false;
  bool _isLoading = true;
  String? _loadError;

  List<Map<String, dynamic>> _notices = [];
  StreamSubscription? _realtimeSub;
  int? _editingId;

  @override
  void initState() {
    super.initState();
    _fetchNotices();
    _subscribeRealtime();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _scrollController.dispose();
    _realtimeSub?.cancel();
    super.dispose();
  }

  void _subscribeRealtime() {
    try {
      _realtimeSub = _client
          .from(NoticeService.table)
          .stream(primaryKey: ['id'])
          .listen((_) {
            if (mounted) _fetchNotices(silent: true);
          });
    } catch (_) {}
  }

  Future<void> _fetchNotices({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }
    try {
      final rows = await _client
          .from(NoticeService.table)
          .select('*')
          .order('created_at', ascending: false);
      if (mounted) {
        setState(() {
          _notices = List<Map<String, dynamic>>.from(rows);
          _isLoading = false;
          _loadError = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadError =
              'Could not load notices. Check your connection and try again. ($e)';
        });
      }
    }
  }

  void _snack(String message, Color color) {
    adminSnack(context, message, color);
  }

  Future<Map<String, String?>> _adminIdentity() async {
    var name = widget.adminName;
    String? id;
    try {
      final session = await SessionService.getSession();
      if (session != null && session.role == UserRole.admin.name) {
        id = session.userId;
        if (name.isEmpty) {
          final auth = AuthService();
          final profile = await auth.getUserById(
              userId: session.userId, role: UserRole.admin);
          name = (profile?['full_name'] ?? '').toString();
        }
      }
    } catch (_) {}
    return {'name': name.isEmpty ? 'Admin' : name, 'id': id};
  }

  Future<void> _publish() async {
    if (_isPublishing) return;
    if (!_formKey.currentState!.validate()) return;
    if (noticeHtmlIsEmpty(_html)) {
      _snack('Please write the notice content.', Canaan.warning);
      return;
    }
    setState(() => _isPublishing = true);
    try {
      final identity = await _adminIdentity();
      final now = DateTime.now().toIso8601String();
      final isNew = _editingId == null;
      int? newNoticeId;
      final noticeTitle = _titleController.text.trim();
      final noticeAudience = _audience;
      if (_editingId != null) {
        await _client.from(NoticeService.table).update({
          'title': _titleController.text.trim(),
          'content': _html,
          'audience': _audience,
          'updated_at': now,
        }).eq('id', _editingId!);
        _snack('✅ Notice updated successfully!', Canaan.teal);
      } else {
        final insert = <String, dynamic>{
          'title': _titleController.text.trim(),
          'content': _html,
          'audience': _audience,
          'status': 'published',
          'created_by': identity['name'],
          'published_at': now,
          'updated_at': now,
        };
        if ((identity['id'] ?? '').isNotEmpty) {
          insert['created_by_id'] = identity['id'];
        }
        try {
          final created = await _client
              .from(NoticeService.table)
              .insert(insert)
              .select('id')
              .single();
          newNoticeId = (created['id'] as num?)?.toInt();
        } catch (_) {
          // created_by_id type may differ — retry without it.
          insert.remove('created_by_id');
          try {
            final created = await _client
                .from(NoticeService.table)
                .insert(insert)
                .select('id')
                .single();
            newNoticeId = (created['id'] as num?)?.toInt();
          } catch (_) {
            // Row may already exist despite the failed round-trip:
            // recover its id instead of publishing a duplicate.
            final recovered = await NotificationService.recoverNewestId(
              table: NoticeService.table,
              match: {'title': noticeTitle},
            );
            newNoticeId = int.tryParse(recovered);
          }
        }
        _snack('✅ Notice published successfully!', Canaan.teal);
      }
      _resetForm();
      await _fetchNotices(silent: true);
      // 🔔 Fan out to the notice audience (new notices only, no edit spam).
      if (isNew && newNoticeId != null) {
        try {
          NotificationService.noticePublished(
            noticeId: newNoticeId.toString(),
            noticeTitle: noticeTitle,
            audience: noticeAudience,
          );
        } catch (_) {}
      }
    } catch (e) {
      _snack('Could not publish. Please try again. ($e)', Canaan.danger);
    } finally {
      if (mounted) setState(() => _isPublishing = false);
    }
  }

  void _resetForm() {
    _formKey.currentState?.reset();
    _titleController.clear();
    if (mounted) {
      setState(() {
        _html = '';
        _composerKey++;
        _audience = NoticeService.audienceAll;
        _editingId = null;
        _showForm = false;
      });
    }
  }

  void _startEdit(Map<String, dynamic> notice) {
    _titleController.text = (notice['title'] ?? '').toString();
    setState(() {
      _html = (notice['content'] ?? '').toString();
      _composerKey++;
      _audience =
          NoticeService.normalizeAudience(notice['audience']?.toString());
      _editingId = (notice['id'] as num?)?.toInt();
      _showForm = true;
    });
    _scrollController.animateTo(0,
        duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
    _snack('Editing mode — formatting is preserved.', Canaan.royal);
  }

  Future<void> _confirmDelete(Map<String, dynamic> notice) async {
    final id = (notice['id'] as num?)?.toInt();
    if (id == null) return;
    final title = (notice['title'] ?? 'this notice').toString();
    final yes = await showAdminConfirm(
      context,
      title: 'Delete Notice?',
      message: 'Are you sure you want to delete "$title"?',
      confirmLabel: 'Delete',
      danger: true,
    );
    if (yes != true) return;
    try {
      await _client.from(NoticeService.table).delete().eq('id', id);
      if (_editingId == id) _resetForm();
      await _fetchNotices(silent: true);
      _snack('Notice deleted.', Canaan.teal);
    } catch (e) {
      _snack('Could not delete. Please try again. ($e)', Canaan.danger);
    }
  }

  void _viewNotice(Map<String, dynamic> notice) {
    showNoticeDialog(
      context,
      title: (notice['title'] ?? '').toString(),
      html: (notice['content'] ?? '').toString(),
      dateTimeLabel: NoticeService.prettyDateTime(
          (notice['published_at'] ?? notice['created_at'])?.toString()),
      audienceLabel:
          'Audience: ${NoticeService.prettyAudience(notice['audience']?.toString())}',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar('Notice Board'),
      body: RefreshIndicator(
        onRefresh: () => _fetchNotices(),
        color: Canaan.royal,
        child: SingleChildScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _headerCard(),
              const SizedBox(height: 12),
              if (_showForm)
                _formCard()
              else
                AdminPrimaryButton(
                  label: '+ Create Notice',
                  icon: Icons.add_rounded,
                  color: Canaan.royal,
                  onPressed: () {
                    setState(() {
                      _showForm = true;
                      _editingId = null;
                    });
                  },
                ),
              const SizedBox(height: 20),
              SectionTitle('Published Notices (${_notices.length})',
                  accent: Canaan.warning),
              const SizedBox(height: 12),
              _historyList(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _headerCard() {
    return const FadeInSlide(
      index: 0,
      child: AdminHeader(
        icon: Icons.campaign_rounded,
        title: 'Notice Board',
        subtitle:
            'Create and share important notices with teachers and students.',
        accent: Canaan.warning,
      ),
    );
  }

  InputDecoration _inputDecoration(String label, String hint) {
    return adminFieldDecoration(label: label, hint: hint);
  }

  Widget _fieldLabel(String text) => fieldLabel(text);

  Widget _formCard() {
    final isEditing = _editingId != null;
    return FadeInSlide(
      index: 1,
      child: AdminCard(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Text(isEditing ? 'Edit Notice' : 'Create Notice',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Canaan.semi(16)),
                ),
                TextButton.icon(
                  onPressed: _isPublishing ? null : _resetForm,
                  icon: const Icon(Icons.close_rounded,
                      size: 16, color: Canaan.muted),
                  label: Text('Cancel',
                      style: Canaan.text(12.5, color: Canaan.muted)),
                ),
              ]),
              const SizedBox(height: 14),
              _fieldLabel('Title'),
              TextFormField(
                controller: _titleController,
                style: GoogleFonts.poppins(fontSize: 14),
                decoration: _inputDecoration(
                    'Title', 'Enter notice title'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Title is required' : null,
              ),
              const SizedBox(height: 14),
              _fieldLabel('Notice Content'),
              NoticeComposer(
                key: ValueKey(_composerKey),
                initialHtml: _html,
                onChanged: (html) => _html = html,
              ),
              const SizedBox(height: 14),
              _fieldLabel('Send To'),
              _audienceRadios(),
              const SizedBox(height: 18),
              if (_isPublishing) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: const LinearProgressIndicator(
                    color: Canaan.royal,
                    backgroundColor: Canaan.border,
                  ),
                ),
                const SizedBox(height: 8),
                Text('Publishing notice…',
                    style: Canaan.text(12.5, color: Canaan.muted)),
                const SizedBox(height: 8),
              ],
              AdminPrimaryButton(
                label: isEditing ? 'Update Notice' : '📢 Publish Notice',
                icon: Icons.campaign_rounded,
                color: Canaan.royal,
                loading: _isPublishing,
                onPressed: _publish,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _audienceRadios() {
    final options = [
      (NoticeService.audienceAll, 'All'),
      (NoticeService.audienceTeachers, 'Teachers'),
      (NoticeService.audienceStudents, 'Students'),
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Canaan.border),
      ),
      child: RadioGroup<String>(
        groupValue: _audience,
        onChanged: (v) {
          if (_isPublishing || v == null) return;
          setState(() => _audience = v);
        },
        child: Column(children: [
          for (final (value, label) in options)
            RadioListTile<String>(
              value: value,
              title: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Canaan.text(14, color: Canaan.ink)),
              activeColor: Canaan.royal,
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              dense: true,
            ),
        ]),
      ),
    );
  }

  Widget _historyList() {
    if (_isLoading) {
      return const AdminLoading();
    }
    if (_loadError != null) {
      return AdminErrorState(
          message: _loadError!, onRetry: () => _fetchNotices());
    }
    if (_notices.isEmpty) {
      return const AdminEmpty(
        icon: Icons.campaign_outlined,
        title: 'No notices published yet.',
        subtitle: 'Tap + Create Notice to share your first notice.',
      );
    }
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _notices.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _noticeCard(_notices[i]),
    );
  }

  Widget _noticeCard(Map<String, dynamic> notice) {
    final id = (notice['id'] as num?)?.toInt();
    final isEditingThis = _editingId == id && _editingId != null;
    final preview = NoticeService.plainTextOf(
        (notice['content'] ?? '').toString());
    return AdminCard(
      radius: 16,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('📢 ${(notice['title'] ?? '').toString()}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Canaan.title(16)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          StatusPill(
              text:
                  'Audience: ${NoticeService.prettyAudience(notice['audience']?.toString())}',
              color: Canaan.purple),
          StatusPill(
              text:
                  'Published: ${NoticeService.prettyDate((notice['published_at'] ?? notice['created_at'])?.toString())}',
              color: Canaan.muted),
          if (isEditingThis)
            const StatusPill(text: 'Editing', color: Canaan.royal),
        ]),
        if (preview.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(preview,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: Canaan.text(13)),
        ],
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          MiniAction(
              label: 'View',
              icon: Icons.visibility_rounded,
              color: Canaan.royal,
              onTap: () => _viewNotice(notice)),
          MiniAction(
              label: 'Edit',
              icon: Icons.edit_rounded,
              color: Canaan.royal,
              onTap: () => _startEdit(notice)),
          MiniAction(
              label: 'Delete',
              icon: Icons.delete_rounded,
              color: Canaan.danger,
              onTap: () => _confirmDelete(notice)),
        ]),
      ]),
    );
  }

  Widget _pill(String text, Color color) =>
      StatusPill(text: text, color: color);
}

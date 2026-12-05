import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/alert_service.dart';
import '../../services/auth_service.dart';
import '../../services/language_service.dart';
import '../../services/session_service.dart';
import '../../widgets/admin_premium.dart';
import '../../widgets/animations.dart';

/// Admin Dashboard → Management → Alerts.
///
/// Create / publish urgent & important alerts with exact audience +
/// section targeting. Published alerts live EXACTLY 24 hours
/// (expires_at = published_at + 24h, fixed — no extension option).
/// Drafts never reach users. Expired rows stay for audit, marked
/// "Expired". Realtime INSERT/UPDATE/DELETE propagates to dashboards.
class AdminAlertsPage extends StatefulWidget {
  final String adminName;
  const AdminAlertsPage({super.key, this.adminName = ''});

  @override
  State<AdminAlertsPage> createState() => _AdminAlertsPageState();
}

class _AdminAlertsPageState extends State<AdminAlertsPage> {
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> _all = [];
  bool _isLoading = true;
  String? _loadError;
  String _search = '';
  String _filterType = '';
  String _filterAudience = '';
  String _filterSection = '';
  String _filterStatus = '';
  String _adminId = '';
  StreamSubscription? _alertSub;

  @override
  void initState() {
    super.initState();
    _init();
    _watchRealtime();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _alertSub?.cancel();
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
      _alertSub = Supabase.instance.client
          .from(AlertService.table)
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
      final rows = await AlertService.fetchAll();
      if (!mounted) return;
      setState(() {
        _all = rows;
        _isLoading = false;
        _loadError = null;
      });
    } catch (e) {
      if (mounted && !silent) {
        setState(() {
          _isLoading = false;
          _loadError =
              'Could not load alerts. Run supabase/alerts.sql once, then retry. ($e)';
        });
      }
    }
  }

  void _snack(String message, Color color) {
    adminSnack(context, message, color);
  }

  List<Map<String, dynamic>> get _visible {
    final q = _search.trim().toLowerCase();
    return _all.where((a) {
      if (q.isNotEmpty) {
        final title = (a['title'] ?? '').toString().toLowerCase();
        final msg = (a['message'] ?? '').toString().toLowerCase();
        if (!title.contains(q) && !msg.contains(q)) return false;
      }
      if (_filterType.isNotEmpty &&
          AlertService.normalizeType((a['alert_type'] ?? '').toString()) !=
              _filterType) {
        return false;
      }
      if (_filterAudience.isNotEmpty &&
          AlertService.normalizeSendTo((a['send_to'] ?? '').toString()) !=
              _filterAudience) {
        return false;
      }
      if (_filterSection.isNotEmpty &&
          AlertService.normalizeTargetSection(
                  (a['section'] ?? '').toString()) !=
              _filterSection) {
        return false;
      }
      if (_filterStatus.isNotEmpty) {
        final status = (a['status'] ?? '').toString();
        if (_filterStatus == 'expired') {
          if (!(status == AlertService.statusPublished &&
              AlertService.isExpired(a))) {
            return false;
          }
        } else if (status != _filterStatus) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  Future<void> _openEditor({Map<String, dynamic>? alert}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AlertEditorSheet(
        alert: alert,
        adminId: _adminId,
      ),
    );
    if (saved == true && mounted) {
      _snack(tr('alert_published'), const Color(0xFF0E9F6E));
      _load(silent: true);
    } else if (saved == false && mounted) {
      _load(silent: true);
    }
  }

  Future<void> _publish(Map<String, dynamic> a) async {
    final ok = await AlertService.publish((a['id'] ?? '').toString());
    if (!mounted) return;
    if (ok) {
      _snack(tr('alert_published'), const Color(0xFF0E9F6E));
      _load(silent: true);
    } else {
      _snack('Could not publish. Please try again.', Colors.red);
    }
  }

  Future<void> _unpublish(Map<String, dynamic> a) async {
    final ok =
        await AlertService.unpublish((a['id'] ?? '').toString());
    if (!mounted) return;
    if (ok) {
      _snack('Moved back to Draft.', const Color(0xFF0E9F6E));
      _load(silent: true);
    } else {
      _snack('Could not update. Please try again.', Colors.red);
    }
  }

  Future<void> _delete(Map<String, dynamic> a) async {
    final yes = await showAdminConfirm(
      context,
      title: 'Delete Alert?',
      message: 'Are you sure you want to delete this alert?',
      confirmLabel: tr('c_delete'),
      danger: true,
    );
    if (yes != true) return;
    final ok =
        await AlertService.remove((a['id'] ?? '').toString());
    if (!mounted) return;
    if (ok) {
      _snack('Alert deleted.', const Color(0xFF0E9F6E));
      _load(silent: true);
    } else {
      _snack('Could not delete. Please try again.', Colors.red);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar(tr('nav_alerts')),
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
                        const SizedBox(height: 14),
                        AdminPrimaryButton(
                          label: '+ ${tr('alert_create')}',
                          icon: Icons.notification_add_rounded,
                          color: Canaan.amberDark,
                          onPressed: () => _openEditor(),
                        ),
                        const SizedBox(height: 14),
                        _searchBox(),
                        const SizedBox(height: 10),
                        _filters(),
                        const SizedBox(height: 16),
                        SectionTitle('All Alerts (${_visible.length})',
                            accent: Canaan.amberDark),
                        const SizedBox(height: 10),
                        if (_loadError != null)
                          _errorCard()
                        else
                          _list(),
                      ]),
                ),
        ),
      ),
    );
  }

  Widget _headerCard() {
    return FadeInSlide(
      index: 0,
      child: const AdminHeader(
        icon: Icons.notification_important_rounded,
        title: 'Alert Management',
        subtitle:
            'Published alerts reach users instantly and expire automatically after 24 hours.',
        accent: Canaan.amberDark,
      ),
    );
  }

  Widget _searchBox() {
    return AdminSearchBar(
      controller: _searchController,
      hint: '🔍 Search title or message...',
      onChanged: (v) => setState(() => _search = v),
      onClear: () {
        _searchController.clear();
        setState(() => _search = '');
      },
    );
  }

  Widget _filters() {
    return Column(
      children: [
        _filterDropdown(
          value: _filterType,
          hint: 'Type: All',
          items: const {
            '': 'Type: All',
            'urgent': 'Urgent',
            'important': 'Important',
            'reminder': 'Reminder',
            'instruction': 'Instruction',
            'general': 'General',
          },
          onChanged: (v) => setState(() => _filterType = v ?? ''),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: _filterDropdown(
              value: _filterAudience,
              hint: 'Audience',
              items: const {
                '': 'Audience: All',
                'teachers': 'Teachers',
                'students': 'Students',
                'both': 'Both',
              },
              onChanged: (v) =>
                  setState(() => _filterAudience = v ?? ''),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _filterDropdown(
              value: _filterSection,
              hint: 'Section',
              items: const {
                '': 'Section: All',
                'sub-junior': 'Sub Junior',
                'junior': 'Junior',
                'senior': 'Senior',
                'all': 'All Sections',
              },
              onChanged: (v) =>
                  setState(() => _filterSection = v ?? ''),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        _filterDropdown(
          value: _filterStatus,
          hint: 'Status',
          items: const {
            '': 'Status: All',
            'published': 'Published',
            'draft': 'Draft',
            'expired': 'Expired',
          },
          onChanged: (v) => setState(() => _filterStatus = v ?? ''),
        ),
      ],
    );
  }

  Widget _filterDropdown({
    required String value,
    required String hint,
    required Map<String, String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Canaan.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          style: GoogleFonts.poppins(
              fontSize: 13, color: Canaan.ink),
          items: [
            for (final e in items.entries)
              DropdownMenuItem(value: e.key, child: Text(e.value)),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _errorCard() {
    return AdminErrorState(
        message: _loadError ?? '', onRetry: () => _load());
  }

  Widget _list() {
    final items = _visible;
    if (items.isEmpty) {
      return AdminEmpty(
        icon: Icons.notifications_off_rounded,
        title: tr('alert_no_alerts'),
        subtitle: tr('alert_caught_up'),
      );
    }
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _card(items[i], i),
    );
  }

  Widget _card(Map<String, dynamic> a, int index) {
    final published =
        (a['status'] ?? '') == AlertService.statusPublished;
    final expired =
        published && AlertService.isExpired(a);
    final color = expired
        ? Colors.grey
        : published
            ? const Color(0xFF0E9F6E)
            : const Color(0xFFF59E0B);
    return FadeInSlide(
      index: index % 6,
      child: AdminCard(
        radius: 16,
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Text((a['title'] ?? '').toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Canaan.title(15)),
                ),
                StatusPill(
                    text: expired
                        ? '● ${tr('alert_expired')}'
                        : published
                            ? '● ${tr('alert_published_st')}'
                            : '● ${tr('alert_draft')}',
                    color: color),
              ]),
              const SizedBox(height: 4),
              Text((a['message'] ?? '').toString(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                      fontSize: 13, color: Colors.grey.shade600)),
              const SizedBox(height: 6),
              Text(
                  '${AlertService.prettyType((a['alert_type'] ?? '').toString())} · ${AlertService.prettySendTo((a['send_to'] ?? '').toString())} · ${AlertService.prettySection((a['section'] ?? '').toString())}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                      fontSize: 12, color: Colors.grey.shade500)),
              if (published) ...[
                Text(
                    'Published: ${AlertService.prettyDateTime((a['published_at'] ?? '').toString())}  •  Expires: ${AlertService.prettyDateTime((a['expires_at'] ?? '').toString())}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                        fontSize: 11.5, color: Colors.grey.shade500)),
              ],
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                MiniAction(
                    label: tr('c_view'),
                    icon: Icons.visibility_rounded,
                    color: Canaan.royal,
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(20)),
                          title: Text((a['title'] ?? '').toString(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16)),
                          content: SingleChildScrollView(
                            child: Text((a['message'] ?? '').toString(),
                                style: GoogleFonts.poppins(
                                    fontSize: 14, height: 1.6)),
                          ),
                          actions: [
                            ElevatedButton(
                              onPressed: () => Navigator.pop(ctx),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Canaan.royal,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(12)),
                                elevation: 0,
                              ),
                              child: Text(tr('c_close'),
                                  style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.w700)),
                            ),
                          ],
                        ),
                      );
                    }),
                if (!published)
                  MiniAction(
                      label: tr('c_edit'),
                      icon: Icons.edit_rounded,
                      color: Canaan.violet,
                      onTap: () => _openEditor(alert: a)),
                if (!published)
                  MiniAction(
                      label: tr('alert_publish'),
                      icon: Icons.send_rounded,
                      color: Canaan.success,
                      onTap: () => _publish(a))
                else
                  MiniAction(
                      label: 'Unpublish',
                      icon: Icons.undo_rounded,
                      color: Canaan.amberDark,
                      onTap: () => _unpublish(a)),
                MiniAction(
                    label: tr('c_delete'),
                    icon: Icons.delete_rounded,
                    color: Canaan.danger,
                    onTap: () => _delete(a)),
              ]),
            ]),
      ),
    );
  }

}

/// Bottom sheet: create (Save Draft / Publish) or edit an alert.
class _AlertEditorSheet extends StatefulWidget {
  final Map<String, dynamic>? alert;
  final String adminId;
  const _AlertEditorSheet({required this.adminId, this.alert});

  @override
  State<_AlertEditorSheet> createState() => _AlertEditorSheetState();
}

class _AlertEditorSheetState extends State<_AlertEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _messageController = TextEditingController();

  String _type = AlertService.typeGeneral;
  String _sendTo = AlertService.toBoth;
  String _section = 'all';
  bool _isSaving = false;

  bool get _isEdit => widget.alert != null;

  @override
  void initState() {
    super.initState();
    final a = widget.alert;
    if (a != null) {
      _titleController.text = (a['title'] ?? '').toString();
      _messageController.text = (a['message'] ?? '').toString();
      _type = AlertService.normalizeType(
          (a['alert_type'] ?? '').toString());
      _sendTo = AlertService.normalizeSendTo(
          (a['send_to'] ?? '').toString());
      _section = AlertService.normalizeTargetSection(
          (a['section'] ?? '').toString());
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  void _snack(String message, Color color) {
    adminSnack(context, message, color);
  }

  Future<void> _save({required bool publish}) async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      if (_isEdit) {
        final ok = await AlertService.update(
          alertId: (widget.alert!['id'] ?? '').toString(),
          title: _titleController.text,
          message: _messageController.text,
          alertType: _type,
          sendTo: _sendTo,
          section: _section,
        );
        if (!mounted) return;
        if (ok) {
          Navigator.pop(context, false); // edited — no publish toast
        } else {
          _snack('Could not save. Please try again.', Colors.red);
        }
        return;
      }
      final id = await AlertService.create(
        title: _titleController.text,
        message: _messageController.text,
        alertType: _type,
        sendTo: _sendTo,
        section: _section,
        adminId: widget.adminId,
        publishNow: publish,
      );
      if (!mounted) return;
      if (id.isEmpty) {
        _snack('Could not save. Please try again.', Colors.red);
        return;
      }
      Navigator.pop(context, publish); // true → "Alert Published Successfully"
      if (!publish) {
        _snack('Draft saved.', const Color(0xFF0E9F6E));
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
        child: SingleChildScrollView(
          controller: scrollController,
          child: Form(
            key: _formKey,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                      _isEdit
                          ? '${tr('c_edit')} Alert'
                          : tr('alert_create'),
                      style: Canaan.title(18)),
                  const SizedBox(height: 14),
                  _label(tr('alert_title')),
                  TextFormField(
                    controller: _titleController,
                    style: GoogleFonts.poppins(fontSize: 14),
                    decoration: _dec('e.g. Important Reminder'),
                    validator: (v) =>
                        v == null || v.trim().isEmpty
                            ? 'Please enter a title.'
                            : null,
                  ),
                  const SizedBox(height: 12),
                  _label(tr('alert_message')),
                  TextFormField(
                    controller: _messageController,
                    maxLines: 5,
                    style: GoogleFonts.poppins(
                        fontSize: 14, height: 1.6),
                    decoration: _dec(
                        'e.g. Please bring your Bible and notebook this Saturday.'),
                    validator: (v) =>
                        v == null || v.trim().isEmpty
                            ? 'Please enter a message.'
                            : null,
                  ),
                  const SizedBox(height: 12),
                  _label(tr('alert_type')),
                  _dropdown(
                    value: _type,
                    items: const {
                      'important': '❗ Important',
                      'reminder': '🔔 Reminder',
                      'instruction': '📋 Instruction',
                      'urgent': '🚨 Urgent',
                      'general': '📢 General',
                    },
                    onChanged: (v) =>
                        setState(() => _type = v ?? _type),
                  ),
                  const SizedBox(height: 12),
                  _label(tr('alert_send_to')),
                  _dropdown(
                    value: _sendTo,
                    items: {
                      'teachers': '👩‍🏫 ${tr('alert_teachers')}',
                      'students': '🎒 ${tr('alert_students')}',
                      'both': '👥 ${tr('alert_both')}',
                    },
                    onChanged: (v) =>
                        setState(() => _sendTo = v ?? _sendTo),
                  ),
                  const SizedBox(height: 12),
                  _label(tr('c_section')),
                  _dropdown(
                    value: _section,
                    items: const {
                      'sub-junior': 'Sub Junior',
                      'junior': 'Junior',
                      'senior': 'Senior',
                      'all': 'All Sections',
                    },
                    onChanged: (v) =>
                        setState(() => _section = v ?? _section),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Canaan.warningTint,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: Canaan.warning
                              .withValues(alpha: 0.25)),
                    ),
                    child: Text(
                        '⏱️ Published alerts are visible for exactly 24 hours, then expire automatically.',
                        style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: const Color(0xFF92400E))),
                  ),
                  const SizedBox(height: 16),
                  if (_isEdit)
                    AdminPrimaryButton(
                      label: tr('c_save'),
                      color: Canaan.royal,
                      loading: _isSaving,
                      onPressed: () => _save(publish: false),
                    )
                  else
                    Row(children: [
                      Expanded(
                        child: AdminOutlineButton(
                          label: 'Save Draft',
                          color: Canaan.royal,
                          onPressed: _isSaving
                              ? null
                              : () => _save(publish: false),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AdminPrimaryButton(
                          label: tr('alert_publish'),
                          color: Canaan.amberDark,
                          loading: _isSaving,
                          onPressed: () => _save(publish: true),
                        ),
                      ),
                    ]),
                ]),
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => fieldLabel(text);

  InputDecoration _dec(String hint) {
    return adminFieldDecoration(hint: hint);
  }

  Widget _dropdown({
    required String value,
    required Map<String, String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Canaan.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          style: GoogleFonts.poppins(
              fontSize: 14, color: Canaan.ink),
          items: [
            for (final e in items.entries)
              DropdownMenuItem(value: e.key, child: Text(e.value)),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}

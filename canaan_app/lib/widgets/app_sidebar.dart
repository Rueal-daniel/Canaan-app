import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'about_canaan.dart';
import 'admin_premium.dart';
import 'animations.dart';
import '../screens/change_credentials_page.dart';
import '../screens/leaderboard_page.dart';
import '../screens/profile_page.dart';
import '../screens/settings_page.dart';
import '../screens/student/my_student_id.dart';
import '../screens/student/my_update.dart';
import '../services/language_service.dart';
import '../services/version_service.dart';
import 'dashboard_design.dart' show dashInitials;

/// Common dashboard drawer for Admin / Teacher / Student.
///
/// Profile header (logo, school name, avatar, name, role, ID chip),
/// the same navigation items in the same order with the same routes,
/// and the About Canaan button anchored at the bottom.
class CanaanSidebar extends StatefulWidget {
  final List<Color> gradient;
  final String fullName;
  final String roleLabel;

  /// 'admin' | 'teacher' | 'student' — decides which table the
  /// Profile button loads.
  final String role;
  final String? photoUrl;

  /// Supabase row id of this person — used to load their ID number.
  final String userId;

  /// Optional label of the currently active item (highlighted).
  final String activeLabel;
  const CanaanSidebar({
    super.key,
    required this.gradient,
    required this.fullName,
    required this.roleLabel,
    required this.role,
    this.photoUrl,
    this.userId = '',
    this.activeLabel = '',
  });

  @override
  State<CanaanSidebar> createState() => _CanaanSidebarState();
}

class _CanaanSidebarState extends State<CanaanSidebar> {
  String _idNumber = '';
  String _versionText = 'Canaan Sunday School · v1.1.0 (0)';

  String get _role => widget.role.trim().toLowerCase();

  String get _roleLabel {
    switch (_role) {
      case 'teacher':
        return tr('role_teacher');
      case 'admin':
        return tr('role_admin');
      default:
        return tr('role_student');
    }
  }

  // Pass-throughs so the shared build code below stays untouched.
  List<Color> get gradient => widget.gradient;
  String get fullName => widget.fullName;
  String get roleLabel => widget.roleLabel;
  String get role => widget.role;
  String? get photoUrl => widget.photoUrl;

  @override
  void initState() {
    super.initState();
    _fetchIdNumber();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    final text = await VersionService.sidebarFooterText();
    if (!mounted) return;
    setState(() => _versionText = text);
  }

  @override
  void didUpdateWidget(CanaanSidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.userId != oldWidget.userId ||
        widget.role != oldWidget.role) {
      _fetchIdNumber();
    }
  }

  Future<void> _fetchIdNumber() async {
    // Students only — teachers/admins have no ID chip.
    if (_role != 'student') return;
    final userId = widget.userId.trim();
    if (userId.isEmpty) return;
    try {
      final row = await Supabase.instance.client
          .from('students')
          .select('student_id_number')
          .eq('id', userId)
          .maybeSingle();
      if (!mounted) return;
      final id = (row?['student_id_number'] ?? '').toString().trim();
      if (id.isNotEmpty) setState(() => _idNumber = id);
    } catch (_) {
      // No ID column yet / no row — the chip simply stays hidden.
    }
  }

  void _openMyId() {
    // Only students open a card from here; staff manage IDs from
    // the Students section (Admin) where generation lives.
    if (_role != 'student') return;
    Navigator.pop(context);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MyStudentIdPage(
          fullName: widget.fullName,
          studentId:
              widget.userId.trim().isEmpty ? null : widget.userId.trim(),
        ),
      ),
    );
  }

  void _go(Widget page) {
    Navigator.pop(context);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = <_NavItem>[
      _NavItem(
        icon: Icons.person_rounded,
        label: tr('nav_profile'),
        color: Canaan.teal,
        onTap: () => _go(ProfilePage(
          role: role,
          fallbackName: fullName,
          photoUrl: photoUrl,
          userId:
              widget.userId.trim().isEmpty ? null : widget.userId.trim(),
        )),
      ),
      if (role == 'teacher' || role == 'student')
        _NavItem(
          icon: Icons.manage_accounts_rounded,
          label: tr('nav_change_credentials'),
          color: Canaan.amberDark,
          onTap: () => _go(ChangeCredentialsPage(
            role: role,
            fullName: fullName,
          )),
        ),
      _NavItem(
        icon: Icons.settings_rounded,
        label: tr('nav_settings'),
        color: Canaan.violet,
        onTap: () => _go(SettingsPage(
          role: role,
          userId: widget.userId,
          fullName: fullName,
          gradient: gradient,
        )),
      ),
      if (_role == 'student')
        _NavItem(
          icon: Icons.assignment_rounded,
          label: tr('nav_my_update'),
          color: Canaan.royal,
          onTap: () => _go(StudentMyUpdatePage(
            fullName: fullName,
            studentId: widget.userId.trim().isEmpty
                ? null
                : widget.userId.trim(),
          )),
        ),
      _NavItem(
        icon: Icons.leaderboard_rounded,
        label: 'Leaderboard',
        color: Canaan.amberDark,
        onTap: () => _go(LeaderboardPage(
          role: _role,
          userId: widget.userId,
        )),
      ),
    ];

    return LangBuilder(
      builder: (_) => Drawer(
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // -- brand + profile header ----------------------------------
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(14, 14, 14, 6),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Canaan.navy,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: Image.asset(
                              'images/canaan logo.png',
                              width: 28,
                              height: 28,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const Icon(
                                  Icons.church_rounded,
                                  size: 26,
                                  color: Canaan.navy),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text('Canaan Sunday School',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    GestureDetector(
                      onTap: _role == 'student' ? _openMyId : null,
                      child: Row(children: [
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: Colors.white
                                    .withValues(alpha: 0.6),
                                width: 2),
                          ),
                          child: CircleAvatar(
                            radius: 24,
                            backgroundColor: Colors.white
                                .withValues(alpha: 0.2),
                            backgroundImage:
                                photoUrl != null && photoUrl!.isNotEmpty
                                    ? NetworkImage(photoUrl!)
                                    : null,
                            onBackgroundImageError:
                                photoUrl != null &&
                                        photoUrl!.isNotEmpty
                                    ? (_, _) {}
                                    : null,
                            child: photoUrl == null ||
                                    photoUrl!.isEmpty
                                ? Text(dashInitials(fullName),
                                    style: GoogleFonts.poppins(
                                        fontSize: 19,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white))
                                : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Text(fullName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.poppins(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white)),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.white
                                        .withValues(alpha: 0.16),
                                    borderRadius:
                                        BorderRadius.circular(20),
                                  ),
                                  child: Text(_roleLabel,
                                      style: GoogleFonts.poppins(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white)),
                                ),
                                if (_role == 'student' &&
                                    widget.userId
                                        .trim()
                                        .isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Container(
                                    padding:
                                        const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.white
                                          .withValues(alpha: 0.16),
                                      borderRadius:
                                          BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                        _idNumber.isEmpty
                                            ? 'ID  PENDING'
                                            : 'ID  $_idNumber',
                                        style: GoogleFonts.poppins(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 1,
                                            color: Colors.white)),
                                  ),
                                ],
                              ]),
                        ),
                      ]),
                    ),
                  ],
                ),
              ),
              // -- scrollable navigation items ------------------------------
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                  itemCount: items.length,
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FadeInSlide(
                      index: i,
                      child: _SidebarTile(
                        item: items[i],
                        active: widget.activeLabel.trim().isNotEmpty &&
                            widget.activeLabel.trim() ==
                                items[i].label,
                      ),
                    ),
                  ),
                ),
              ),
              // -- About Canaan pinned at the bottom --------------------------
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
                child: _SidebarTile(
                  item: _NavItem(
                    icon: Icons.church_rounded,
                    label: tr('nav_about'),
                    color: Canaan.navy,
                    onTap: () {
                      Navigator.pop(context);
                      showAboutCanaan(context);
                    },
                  ),
                  active: false,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  _versionText,
                  style: GoogleFonts.poppins(
                      fontSize: 11, color: Canaan.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _NavItem({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
}

/// Premium navigation tile with press feedback and active indication.
class _SidebarTile extends StatefulWidget {
  final _NavItem item;
  final bool active;
  const _SidebarTile({required this.item, required this.active});

  @override
  State<_SidebarTile> createState() => _SidebarTileState();
}

class _SidebarTileState extends State<_SidebarTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return Material(
      color: widget.active
          ? Canaan.navy.withValues(alpha: 0.07)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: item.onTap,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        borderRadius: BorderRadius.circular(14),
        child: AnimatedScale(
          scale: _pressed ? 0.98 : 1.0,
          duration: const Duration(milliseconds: 120),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
                horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: widget.active
                    ? Canaan.navy.withValues(alpha: 0.25)
                    : Canaan.border,
              ),
            ),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: item.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(item.icon, color: item.color, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Canaan.ink)),
              ),
              if (widget.active)
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Canaan.navy,
                    shape: BoxShape.circle,
                  ),
                )
              else
                const Icon(Icons.chevron_right_rounded,
                    color: Canaan.muted, size: 19),
            ]),
          ),
        ),
      ),
    );
  }
}

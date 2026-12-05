import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Canaan Admin — premium design system.
///
/// Deep navy + royal blue on a light blue-grey canvas. Solid colors
/// only (no gradients), white cards with hairline borders and soft
/// shadows, Poppins throughout. Used by every Admin screen so the
/// whole Admin side shares one visual language.
///
/// RULES for Admin pages:
///   • Scaffold background: [Canaan.bg]
///   • AppBar: [adminAppBar] (solid navy, white title)
///   • Page hero: [AdminHeader] (solid navy card)
///   • Content cards: [AdminCard] / feature widgets below
///   • Inputs: [adminFieldDecoration] + [FieldLabel]
///   • Buttons: [AdminPrimaryButton] / [AdminOutlineButton] / [MiniAction]
///   • Feedback: [adminSnack], [showAdminConfirm], [AdminEmpty],
///     [AdminErrorState], [AdminLoading]
/// All data, routes, Supabase calls and user-visible strings stay
/// exactly as they were — this file only changes how things look.

class Canaan {
  static const navy = Color(0xFF0B2A5B);
  static const navyDeep = Color(0xFF081F44);
  static const royal = Color(0xFF1565C0);
  static const sky = Color(0xFF42A5F5);
  static const skyTint = Color(0xFFE8F1FD);
  static const teal = Color(0xFF0E9F6E);
  static const tealTint = Color(0xFFE3F4EE);

  static const bg = Color(0xFFF2F5F9);
  static const card = Colors.white;
  static const border = Color(0xFFE8EEF6);

  static const ink = Color(0xFF0F172A);
  static const body = Color(0xFF374151);
  static const muted = Color(0xFF64748B);

  static const danger = Color(0xFFEF4444);
  static const dangerTint = Color(0xFFFDECEC);
  static const warning = Color(0xFFF59E0B);
  static const warningTint = Color(0xFFFEF3E2);
  static const amberDark = Color(0xFFB45309);
  static const success = Color(0xFF0E9F6E);
  static const purple = Color(0xFF7B1FA2);
  static const purpleTint = Color(0xFFF3EAF9);
  static const violet = Color(0xFF6D28D9);

  static TextStyle title(double size, {Color color = ink}) =>
      GoogleFonts.poppins(
          fontSize: size, fontWeight: FontWeight.w700, color: color);

  static TextStyle semi(double size, {Color color = ink}) =>
      GoogleFonts.poppins(
          fontSize: size, fontWeight: FontWeight.w600, color: color);

  static TextStyle text(double size, {Color color = body}) =>
      GoogleFonts.poppins(fontSize: size, color: color);

  static TextStyle meta(double size, {Color color = muted}) =>
      GoogleFonts.poppins(
          fontSize: size, fontWeight: FontWeight.w500, color: color);

  static BoxDecoration cardDeco({double radius = 18}) => BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      );
}

/// Standard Admin AppBar: solid deep navy, white title, no elevation.
AppBar adminAppBar(
  String title, {
  List<Widget>? actions,
  PreferredSizeWidget? bottom,
  bool centerTitle = false,
  Widget? titleWidget,
}) {
  return AppBar(
    elevation: 0,
    scrolledUnderElevation: 0,
    backgroundColor: Canaan.navy,
    foregroundColor: Colors.white,
    iconTheme: const IconThemeData(color: Colors.white),
    centerTitle: centerTitle,
    title: titleWidget ??
        Text(title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
                fontSize: 17.5,
                fontWeight: FontWeight.w600,
                color: Colors.white)),
    actions: actions,
    bottom: bottom,
  );
}

/// Standard Admin page shell: light canvas + navy AppBar + SafeArea.
class AdminScaffold extends StatelessWidget {
  final String title;
  final Widget? titleWidget;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;
  final Widget body;
  final Widget? floatingActionButton;
  final Widget? drawer;
  const AdminScaffold({
    super.key,
    required this.title,
    required this.body,
    this.titleWidget,
    this.actions,
    this.bottom,
    this.floatingActionButton,
    this.drawer,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Canaan.bg,
      drawer: drawer,
      appBar: adminAppBar(title,
          titleWidget: titleWidget, actions: actions, bottom: bottom),
      body: SafeArea(child: body),
      floatingActionButton: floatingActionButton,
    );
  }
}

/// Page hero: solid navy card with a tinted icon chip, white title and
/// soft subtitle. One accent color per feature (icon chip only).
class AdminHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final Widget? trailing;
  const AdminHeader({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.accent = Canaan.royal,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Canaan.navy,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: Colors.white, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white)),
                const SizedBox(height: 3),
                Text(subtitle,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        color: Colors.white.withValues(alpha: 0.82))),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 10),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Section heading with a slim accent bar and optional trailing widget.
class SectionTitle extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final Color accent;
  const SectionTitle(this.title,
      {super.key, this.trailing, this.accent = Canaan.royal});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(
            color: accent,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: Canaan.ink)),
        ),
        trailing ?? const SizedBox.shrink(),
      ],
    );
  }
}

/// White content card.
class AdminCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  const AdminCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 18,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      width: double.infinity,
      padding: padding,
      decoration: Canaan.cardDeco(radius: radius),
      child: child,
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: card,
      ),
    );
  }
}

/// Compact statistic card for dashboard grids.
class StatCard extends StatelessWidget {
  final String label;
  final String value;
  final String? subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final String? badge;
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.subtitle,
    this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const Spacer(),
              if (badge != null && badge!.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: Canaan.danger,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(badge!,
                      style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: Canaan.ink,
                  height: 1.0)),
          const SizedBox(height: 2),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Canaan.ink)),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 1),
            Text(subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                    fontSize: 11, color: Canaan.muted)),
          ],
        ],
      ),
    );
  }
}

/// Compact icon card for quick-link grids.
class QuickGridCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? sub;
  final Color color;
  final VoidCallback onTap;
  final String? badge;
  const QuickGridCard({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.sub,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      radius: 16,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              if (badge != null && badge!.isNotEmpty)
                Positioned(
                  right: -8,
                  top: -8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: Canaan.danger,
                      borderRadius: BorderRadius.circular(20),
                      border:
                          Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: Text(badge!,
                        style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.white)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Canaan.ink,
                  height: 1.25)),
          if (sub != null && sub!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(sub!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                    fontSize: 10.5, color: Canaan.muted)),
          ],
        ],
      ),
    );
  }
}

/// Rounded status pill.
class StatusPill extends StatelessWidget {
  final String text;
  final Color color;
  const StatusPill({super.key, required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color)),
    );
  }
}

/// Circular avatar with photo or initials.
class PersonAvatar extends StatelessWidget {
  final String name;
  final String photoUrl;
  final double radius;
  final Color color;
  final VoidCallback? onError;
  const PersonAvatar({
    super.key,
    required this.name,
    this.photoUrl = '',
    this.radius = 22,
    this.color = Canaan.royal,
    this.onError,
  });

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts[0].isEmpty) return '?';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts[0][0]}${parts[parts.length - 1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: color.withValues(alpha: 0.12),
      backgroundImage:
          photoUrl.isNotEmpty ? NetworkImage(photoUrl) : null,
      onBackgroundImageError:
          photoUrl.isNotEmpty ? (_, _) { onError?.call(); } : null,
      child: photoUrl.isEmpty
          ? Text(_initials,
              style: GoogleFonts.poppins(
                  fontSize: radius * 0.72,
                  fontWeight: FontWeight.w700,
                  color: color))
          : null,
    );
  }
}

/// Standard person row: avatar, name, detail lines, pills, actions.
class PersonTile extends StatelessWidget {
  final String name;
  final String photoUrl;
  final Color avatarColor;
  final List<Widget> meta;
  final List<Widget> pills;
  final Widget? trailing;
  final VoidCallback? onTap;
  const PersonTile({
    super.key,
    required this.name,
    this.photoUrl = '',
    this.avatarColor = Canaan.royal,
    this.meta = const [],
    this.pills = const [],
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      radius: 16,
      child: Row(
        children: [
          PersonAvatar(
              name: name,
              photoUrl: photoUrl,
              color: avatarColor,
              radius: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: Canaan.ink)),
                ...meta,
                if (pills.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, children: pills),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Small meta text line for [PersonTile].
Widget tileMeta(String text) => Padding(
      padding: const EdgeInsets.only(top: 1),
      child: Text(text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style:
              GoogleFonts.poppins(fontSize: 12, color: Canaan.muted)),
    );

/// Standard text-field decoration for Admin forms.
InputDecoration adminFieldDecoration({
  String? hint,
  String? label,
  Widget? prefixIcon,
  Widget? suffixIcon,
}) {
  OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c, width: w),
      );
  return InputDecoration(
    hintText: hint,
    labelText: label,
    hintStyle: GoogleFonts.poppins(fontSize: 13.5, color: Canaan.muted),
    labelStyle: GoogleFonts.poppins(fontSize: 13.5, color: Canaan.muted),
    prefixIcon: prefixIcon,
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: const Color(0xFFF8FAFC),
    contentPadding:
        const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    enabledBorder: border(const Color(0xFFE2E8F0), 1),
    focusedBorder: border(Canaan.royal, 1.6),
    errorBorder: border(Canaan.danger, 1),
    focusedErrorBorder: border(Canaan.danger, 1.6),
  );
}

/// Form field label.
Widget fieldLabel(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text,
          style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Canaan.ink)),
    );

/// Standard search field.
class AdminSearchBar extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;
  const AdminSearchBar({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: GoogleFonts.poppins(fontSize: 14, color: Canaan.ink),
      decoration: adminFieldDecoration(
        hint: hint,
        prefixIcon:
            const Icon(Icons.search_rounded, color: Canaan.royal, size: 20),
        suffixIcon: onClear == null
            ? null
            : IconButton(
                icon: const Icon(Icons.clear_rounded,
                    color: Canaan.muted, size: 18),
                onPressed: onClear,
              ),
      ).copyWith(
        filled: true,
        fillColor: Colors.white,
      ),
    );
  }
}

/// Primary filled button.
class AdminPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;
  final Color color;
  const AdminPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.icon,
    this.color = Canaan.royal,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          disabledBackgroundColor: color.withValues(alpha: 0.6),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          elevation: 0,
        ),
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2.5))
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 19),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Secondary outlined button.
class AdminOutlineButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final IconData? icon;
  const AdminOutlineButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = Canaan.royal,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: color.withValues(alpha: 0.5), width: 1.4),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 19),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                      fontSize: 15, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact pill action used inside cards (View / Edit / Approve …).
class MiniAction extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const MiniAction({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
            Text(label,
                style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: color)),
          ],
        ),
      ),
    );
  }
}

/// Modern rounded confirmation dialog. Returns true when confirmed.
Future<bool> showAdminConfirm(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  bool danger = false,
  String cancelLabel = 'Cancel',
}) async {
  final yes = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20)),
      title: Text(title,
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700)),
      content: Text(message,
          style: GoogleFonts.poppins(
              fontSize: 13.5, color: Canaan.body)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(cancelLabel,
              style: GoogleFonts.poppins(color: Canaan.muted)),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: ElevatedButton.styleFrom(
            backgroundColor:
                danger ? Canaan.danger : Canaan.royal,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
            elevation: 0,
          ),
          child: Text(confirmLabel,
              style:
                  GoogleFonts.poppins(fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
  return yes == true;
}

/// Floating snackbar with Poppins text.
void adminSnack(BuildContext context, String message, Color color) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message, style: GoogleFonts.poppins()),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10)),
    ),
  );
}

/// Empty-list placeholder.
class AdminEmpty extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  const AdminEmpty(
      {super.key,
      required this.icon,
      required this.title,
      this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding:
          const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      decoration: Canaan.cardDeco(radius: 18),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Canaan.skyTint,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, size: 30, color: Canaan.royal),
          ),
          const SizedBox(height: 12),
          Text(title,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: Canaan.ink)),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle!,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                    fontSize: 12.5, color: Canaan.muted)),
          ],
        ],
      ),
    );
  }
}

/// Error placeholder with retry.
class AdminErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const AdminErrorState(
      {super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: Canaan.cardDeco(radius: 18),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded,
              size: 44, color: Canaan.warning),
          const SizedBox(height: 10),
          Text(message,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                  fontSize: 13, color: Canaan.body)),
          const SizedBox(height: 12),
          SizedBox(
            height: 44,
            child: ElevatedButton(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(
                backgroundColor: Canaan.royal,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              child: Text('Retry',
                  style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Centered loading indicator.
class AdminLoading extends StatelessWidget {
  final double topPadding;
  const AdminLoading({super.key, this.topPadding = 48});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: topPadding),
      child: const Center(
          child: CircularProgressIndicator(color: Canaan.royal)),
    );
  }
}

// ---------------------------------------------------------------------------
// Lightweight charts (no packages — CustomPainter only, safe on low-end
// Android devices). Values are 0..100 percentages unless stated.
// ---------------------------------------------------------------------------

/// One slice of a donut chart.
class DonutSlice {
  final String label;
  final double value;
  final Color color;
  const DonutSlice(this.label, this.value, this.color);
}

/// Donut chart with center total and legend. Empty-safe.
class AdminDonut extends StatelessWidget {
  final List<DonutSlice> slices;
  final String centerTop;
  final String centerBottom;
  final double size;
  const AdminDonut({
    super.key,
    required this.slices,
    required this.centerTop,
    this.centerBottom = '',
    this.size = 150,
  });

  @override
  Widget build(BuildContext context) {
    final total = slices.fold<double>(0, (a, s) => a + s.value);
    return Column(
      children: [
        SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _DonutPainter(slices, total),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(centerTop,
                      style: GoogleFonts.poppins(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Canaan.ink,
                          height: 1.0)),
                  if (centerBottom.isNotEmpty)
                    Text(centerBottom,
                        style: GoogleFonts.poppins(
                            fontSize: 11, color: Canaan.muted)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 14,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final s in slices)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                        color: s.color,
                        borderRadius: BorderRadius.circular(3)),
                  ),
                  const SizedBox(width: 6),
                  Text('${s.label} ${s.value.toInt()}',
                      style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Canaan.body)),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<DonutSlice> slices;
  final double total;
  _DonutPainter(this.slices, this.total);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    const stroke = 18.0;
    if (total <= 0) {
      final p = Paint()
        ..color = const Color(0xFFE8EEF6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawCircle(center, radius - stroke / 2, p);
      return;
    }
    var start = -math.pi / 2;
    for (final s in slices) {
      final sweep = (s.value / total) * math.pi * 2;
      final p = Paint()
        ..color = s.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(
          Rect.fromCircle(center: center, radius: radius - stroke / 2),
          start,
          sweep,
          false,
          p);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.slices != slices || old.total != total;
}

/// Vertical bar chart (up to ~7 bars), percentage or count values.
class AdminBars extends StatelessWidget {
  final List<String> labels;
  final List<double> values;
  final List<double>? values2;
  final Color color;
  final Color color2;
  final double height;
  final bool showPercent;
  const AdminBars({
    super.key,
    required this.labels,
    required this.values,
    this.values2,
    this.color = Canaan.royal,
    this.color2 = Canaan.sky,
    this.height = 170,
    this.showPercent = true,
  });

  @override
  Widget build(BuildContext context) {
    final n = math.min(labels.length, values.length);
    if (n == 0) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text('No data yet',
              style: GoogleFonts.poppins(
                  fontSize: 12.5, color: Canaan.muted)),
        ),
      );
    }
    final hasSecond =
        values2 != null && values2!.length >= n;
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (ctx, cons) {
          final gap = n > 1 ? 8.0 : 0.0;
          final bw =
              ((cons.maxWidth - gap * (n - 1)) / n).clamp(24.0, 64.0);
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < n; i++)
                _BarCol(
                  label: labels[i],
                  value: values[i].clamp(0, 100),
                  value2: hasSecond ? values2![i].clamp(0, 100) : null,
                  width: bw,
                  height: height - 26,
                  color: color,
                  color2: color2,
                  showPercent: showPercent,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _BarCol extends StatelessWidget {
  final String label;
  final double value;
  final double? value2;
  final double width;
  final double height;
  final Color color;
  final Color color2;
  final bool showPercent;
  const _BarCol({
    required this.label,
    required this.value,
    required this.width,
    required this.height,
    required this.color,
    required this.color2,
    required this.showPercent,
    this.value2,
  });

  @override
  Widget build(BuildContext context) {
    final barW = value2 == null ? width : (width - 5) / 2;
    return SizedBox(
      width: width,
      height: height + 26,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
              showPercent
                  ? '${value.toStringAsFixed(0)}%'
                  : value.toStringAsFixed(0),
              style: GoogleFonts.poppins(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: Canaan.ink)),
          const SizedBox(height: 4),
          SizedBox(
            height: height - 22,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _oneBar(barW, value, color),
                if (value2 != null) ...[
                  const SizedBox(width: 5),
                  _oneBar(barW, value2!, color2),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 20,
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                    fontSize: 10.5, color: Canaan.muted)),
          ),
        ],
      ),
    );
  }

  Widget _oneBar(double w, double v, Color c) {
    final h = ((height - 22) * (v / 100)).clamp(4.0, height - 22);
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: c,
        borderRadius: const BorderRadius.vertical(
            top: Radius.circular(6)),
      ),
    );
  }
}

/// White card wrapping a chart with title, subtitle and optional legend.
class ChartCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;
  final Widget? legend;
  const ChartCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.legend,
  });

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Canaan.ink)),
          const SizedBox(height: 2),
          Text(subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                  fontSize: 12, color: Canaan.muted)),
          const SizedBox(height: 12),
          child,
          if (legend != null) ...[
            const SizedBox(height: 10),
            legend!,
          ],
        ],
      ),
    );
  }
}

/// Two-dot legend row (e.g. Present / Absent).
Widget duoLegend(Color a, String la, Color b, String lb) => Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
                color: a, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(la,
            style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Canaan.body)),
        const SizedBox(width: 16),
        Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
                color: b, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(lb,
            style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Canaan.body)),
      ],
    );

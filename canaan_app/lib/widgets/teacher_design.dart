import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Minimal teacher design system — restored so existing pages compile.
class TeacherColors {
  static const bg = Color(0xFFF4F6FB);
  static const ink = Color(0xFF0F172A);
  static const body = Color(0xFF374151);
  static const muted = Color(0xFF64748B);
  static const cardBorder = Color(0xFFE2E8F0);
  static const card = Colors.white;
  static const primary = Color(0xFF6D28D9);
  static const primaryDark = Color(0xFF2E1065);
  static const success = Color(0xFF22C55E);
  static const successTint = Color(0xFFDCFCE7);
  static const danger = Color(0xFFEF4444);
  static const dangerTint = Color(0xFFFDECEC);
  static const warning = Color(0xFFF59E0B);
  static const warningTint = Color(0xFFFEF3E2);
  static const info = Color(0xFF1565C0);
  static const infoTint = Color(0xFFE8F1FD);
  static const surface = Color(0xFFF8FAFC);

  static BoxDecoration cardDecoration({double radius = 18}) {
    return BoxDecoration(
      color: card,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: cardBorder),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.04),
          blurRadius: 14,
          offset: const Offset(0, 5),
        ),
      ],
    );
  }
}

TextStyle teacherHeading(double size, {Color color = TeacherColors.ink}) {
  return GoogleFonts.poppins(
    fontSize: size,
    fontWeight: FontWeight.w700,
    color: color,
  );
}

TextStyle teacherSubheading(double size,
    {Color color = TeacherColors.ink, FontWeight weight = FontWeight.w600}) {
  return GoogleFonts.poppins(
    fontSize: size,
    fontWeight: weight,
    color: color,
  );
}

TextStyle teacherBody(double size,
    {Color color = TeacherColors.body, FontWeight weight = FontWeight.w500}) {
  return GoogleFonts.poppins(
    fontSize: size,
    fontWeight: weight,
    color: color,
  );
}

TextStyle teacherMeta(double size,
    {Color color = TeacherColors.muted,
    FontWeight weight = FontWeight.w500}) {
  return GoogleFonts.poppins(
    fontSize: size,
    fontWeight: weight,
    color: color,
  );
}

class TeacherSectionHeading extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? accentColor;
  const TeacherSectionHeading({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.accentColor,
  });
  @override
  Widget build(BuildContext context) {
    final color = accentColor ?? TeacherColors.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (icon != null) ...[
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(
                title,
                style: teacherHeading(17),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(subtitle!, style: teacherMeta(12.5)),
        ],
      ],
    );
  }
}

class TeacherStatCard extends StatelessWidget {
  final String label;
  final String value;
  final String? subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final String? badge;
  const TeacherStatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.color = TeacherColors.primary,
    this.subtitle,
    this.onTap,
    this.badge,
  });
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: TeacherColors.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: TeacherColors.cardBorder),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(icon, color: color, size: 22),
                  ),
                  if (badge != null && badge!.isNotEmpty) ...[
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: TeacherColors.danger,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        badge!,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: TeacherColors.ink,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: teacherMeta(12.5),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: teacherMeta(11),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TeacherInfoCard extends StatelessWidget {
  final Widget child;
  final String? title;
  final IconData? icon;
  final Color? accentColor;
  const TeacherInfoCard({
    super.key,
    required this.child,
    this.title,
    this.icon,
    this.accentColor,
  });
  @override
  Widget build(BuildContext context) {
    final color = accentColor ?? TeacherColors.primary;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: TeacherColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TeacherColors.cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, color: color, size: 20),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(
                      title!,
                      style: teacherHeading(16),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: TeacherColors.cardBorder),
          ],
          Padding(
            padding: title == null ? const EdgeInsets.all(20) : const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: child,
          ),
        ],
      ),
    );
  }
}

class TeacherStudentCard extends StatelessWidget {
  final String name;
  final String? section;
  final String? username;
  final String? photoUrl;
  final List<Widget> actions;
  final Color? accentColor;
  final VoidCallback? onTap;
  const TeacherStudentCard({
    super.key,
    required this.name,
    this.section,
    this.username,
    this.photoUrl,
    required this.actions,
    this.accentColor,
    this.onTap,
  });
  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts[0].isEmpty) return '?';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts[0][0]}${parts[parts.length - 1][0]}'.toUpperCase();
  }
  @override
  Widget build(BuildContext context) {
    final color = accentColor ?? TeacherColors.primary;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: TeacherColors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: TeacherColors.cardBorder),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF6D28D9), Color(0xFFA78BFA)],
                  ),
                  shape: BoxShape.circle,
                ),
                child: Text(_initials(name),
                    style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: teacherBody(14, weight: FontWeight.w700),
                    ),
                    if (username != null && username!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        '@$username',
                        style: teacherMeta(12),
                      ),
                    ],
                    if (section != null && section!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          section!,
                          style: teacherMeta(11, weight: FontWeight.w700).copyWith(color: color),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              ...actions,
            ],
          ),
        ),
      ),
    );
  }
}

class TeacherStatusChip extends StatelessWidget {
  final String text;
  final Color color;
  final bool filled;
  const TeacherStatusChip({
    super.key,
    required this.text,
    this.color = TeacherColors.primary,
    this.filled = false,
  });
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: filled ? color : color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: filled ? null : Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        text,
        style: teacherMeta(11.5, weight: FontWeight.w700).copyWith(color: filled ? Colors.white : color),
      ),
    );
  }
}

class TeacherAttendanceOption extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  final String current;
  final bool enabled;
  final VoidCallback onTap;
  const TeacherAttendanceOption({
    super.key,
    required this.value,
    required this.label,
    required this.color,
    required this.current,
    this.enabled = true,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final selected = current == value;
    final shownColor = enabled ? color : Colors.grey.shade400;
    return Expanded(
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? shownColor : shownColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: selected && enabled ? Colors.white : shownColor,
            ),
          ),
        ),
      ),
    );
  }
}

class TeacherStatusOption extends StatelessWidget {
  final String value;
  final String title;
  final String subtitle;
  final Color color;
  final String current;
  final bool isSaving;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  const TeacherStatusOption({
    super.key,
    required this.value,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.current,
    this.isSaving = false,
    required this.selected,
    required this.onTap,
    this.icon,
  });
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.1) : TeacherColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? color : Colors.grey.shade200,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
              color: selected ? color : Colors.grey.shade400,
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? color : TeacherColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: teacherMeta(12),
                  ),
                ],
              ),
            ),
            if (isSaving && selected)
              const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
          ],
        ),
      ),
    );
  }
}

class TeacherEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Color? iconColor;
  const TeacherEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.iconColor,
  });
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 44, horizontal: 24),
      decoration: BoxDecoration(
        color: TeacherColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TeacherColors.cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: (iconColor ?? TeacherColors.primary).withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 52, color: iconColor ?? TeacherColors.primary),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: teacherHeading(15),
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: teacherMeta(12.5),
            ),
          ],
        ],
      ),
    );
  }
}

class TeacherLoading extends StatelessWidget {
  final Color? color;
  const TeacherLoading({super.key, this.color});
  @override
  Widget build(BuildContext context) {
    return Center(
      child: CircularProgressIndicator(
        color: color ?? TeacherColors.primary,
      ),
    );
  }
}

class TeacherErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final Color? color;
  const TeacherErrorState({
    super.key,
    required this.message,
    required this.onRetry,
    this.color,
  });
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: (color ?? TeacherColors.danger).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.cloud_off_rounded,
                  size: 48, color: color ?? TeacherColors.danger),
            ),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: teacherMeta(13),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: onRetry,
                style: ElevatedButton.styleFrom(
                  backgroundColor: color ?? TeacherColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                child: Text('Retry',
                    style: teacherBody(14.5, weight: FontWeight.w700)
                        .copyWith(color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TeacherPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;
  final Color? backgroundColor;
  final Color? foregroundColor;
  const TeacherPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.loading = false,
    this.icon,
    this.backgroundColor,
    this.foregroundColor,
  });
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: loading || onPressed == null ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor ?? TeacherColors.primary,
          foregroundColor: foregroundColor ?? Colors.white,
          disabledBackgroundColor:
              (backgroundColor ?? TeacherColors.primary).withValues(alpha: 0.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          elevation: 0,
        ),
        child: loading
            ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2.5))
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20),
                    const SizedBox(width: 8),
                  ],
                  Text(label,
                      style: teacherBody(15, weight: FontWeight.w700)),
                ],
              ),
      ),
    );
  }
}

class TeacherOutlineButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  const TeacherOutlineButton({
    super.key,
    required this.label,
    this.onPressed,
    this.color,
  });
  @override
  Widget build(BuildContext context) {
    final c = color ?? TeacherColors.primary;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: c,
        side: BorderSide(color: c),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Text(label,
          style: teacherBody(14, weight: FontWeight.w600)),
    );
  }
}

class TeacherSearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;
  final IconData? prefixIcon;
  const TeacherSearchField({
    super.key,
    required this.controller,
    required this.hint,
    this.onChanged,
    this.onClear,
    this.prefixIcon,
  });
  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: teacherBody(14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: teacherMeta(14).copyWith(color: Colors.grey.shade400),
        prefixIcon: Icon(prefixIcon ?? Icons.search_rounded,
            color: TeacherColors.primary),
        suffixIcon: controller.text.isNotEmpty && onClear != null
            ? IconButton(
                icon: const Icon(Icons.clear_rounded, size: 20),
                onPressed: onClear,
              )
            : null,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: Colors.grey.shade200)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: TeacherColors.primary, width: 2)),
      ),
    );
  }
}

Future<bool?> teacherConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Yes',
  String cancelLabel = 'Cancel',
  Color confirmColor = TeacherColors.danger,
}) {
  return showDialog<bool?>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(title,
          style: teacherHeading(17)),
      content: Text(message, style: teacherMeta(14)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(cancelLabel, style: teacherMeta(14)),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: ElevatedButton.styleFrom(
            backgroundColor: confirmColor,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
            elevation: 0,
          ),
          child: Text(confirmLabel,
              style: teacherBody(14, weight: FontWeight.w700)
                  .copyWith(color: Colors.white)),
        ),
      ],
    ),
  );
}

void teacherSnack(BuildContext context, String message, Color color) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message, style: teacherBody(14)),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );
}

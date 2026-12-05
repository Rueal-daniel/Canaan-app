import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/android_notification_service.dart';

/// Modern popup asking the user to enable Android phone notifications.
///
/// Shown when notification permission is disabled. Tapping "Enable
/// Notifications" requests the permission; if the user previously
/// denied and Android requires Settings, "Open Settings" is offered.
/// "Maybe Later" dismisses without blocking the app.
class NotificationPermissionPopup extends StatelessWidget {
  const NotificationPermissionPopup({super.key});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      title: Text(
        'Enable Notifications',
        style: GoogleFonts.poppins(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: const Color(0xFF0F172A),
        ),
      ),
      content: Text(
        'Stay updated with important Canaan announcements, attendance updates, '
        'new tasks, reports, and other notifications directly on your phone.',
        style: GoogleFonts.poppins(
          fontSize: 14,
          color: const Color(0xFF374151),
          height: 1.4,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(
            'Maybe Later',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF64748B),
            ),
          ),
        ),
        const SizedBox(width: 8),
        ElevatedButton(
          onPressed: () async {
            Navigator.pop(context, true);
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF1565C0),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 0,
          ),
          child: Text(
            'Enable Notifications',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
      actionsAlignment: MainAxisAlignment.end,
    );
  }
}

/// Wrapper widget that checks Android notification permission and shows
/// the permission popup when needed.
///
/// Place this in the build tree of each dashboard (Admin / Teacher /
/// Student). It shows the popup at most once per session.
class NotificationPermissionWrapper extends StatefulWidget {
  final Widget child;
  const NotificationPermissionWrapper({super.key, required this.child});

  @override
  State<NotificationPermissionWrapper> createState() =>
      _NotificationPermissionWrapperState();
}

class _NotificationPermissionWrapperState
    extends State<NotificationPermissionWrapper> {
  final AndroidNotificationService _notifService =
      AndroidNotificationService.instance;
  bool _popupShown = false;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _notifService.initialize();
    final shouldShow = await _notifService.shouldShowPermissionPopup();
    if (!mounted) return;
    setState(() => _initialized = true);
    if (shouldShow) {
      await Future.delayed(const Duration(milliseconds: 500));
      if (!mounted) return;
      setState(() => _popupShown = true);
    }
  }

  Future<void> _handlePermissionResult(bool granted) async {
    await _notifService.markPermissionPopupShown();
    if (!mounted) return;
    setState(() => _popupShown = false);
    if (granted) {
      // Permission granted — re-check if popup should still show
      final stillShould = await _notifService.shouldShowPermissionPopup();
      if (!mounted) return;
      setState(() => _popupShown = stillShould);
    }
  }

  Future<void> _openSettings() async {
    await _notifService.openNotificationSettings();
  }

  @override
  Widget build(BuildContext context) {
    if (!_initialized) {
      return widget.child; // show child while initializing
    }

    return widget.child;
  }

  /// Show the permission popup as a modal (called from parent when ready).
  Future<bool?> showIfNeeded() async {
    if (_popupShown) return null;
    final shouldShow = await _notifService.shouldShowPermissionPopup();
    if (!shouldShow) return null;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const NotificationPermissionPopup(),
    );

    if (result == true) {
      final granted = await _notifService.requestNotificationPermission();
      await _handlePermissionResult(granted);
      return granted;
    } else {
      await _notifService.markPermissionPopupShown();
      if (!mounted) return false;
      setState(() => _popupShown = false);
      return false;
    }
  }
}

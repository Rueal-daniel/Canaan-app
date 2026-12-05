import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import 'admin_premium.dart';

/// Shows a confirmation dialog before opening the phone dialer.
///
/// When the user taps "Call", the device's default phone/dialer app is
/// opened with [phoneNumber] pre-filled (via a `tel:` URI). The user must
/// manually initiate the call from the dialer — it is not auto-placed.
///
/// Tapping "Cancel" or dismissing does nothing.
///
/// Handles missing/invalid numbers gracefully and shows a suitable message
/// on Web/Desktop where `tel:` handling may not be available.
Future<void> showCallConfirmationPopup(
  BuildContext context, {
  required String phoneNumber,
}) async {
  final number = phoneNumber.trim();
  if (number.isEmpty) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'No phone number available to call.',
            style: TextStyle(fontSize: 13),
          ),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
    return;
  }

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => _CallConfirmationDialog(phoneNumber: number),
  );

  if (confirmed == true && context.mounted) {
    await _launchDialer(number, context: context);
  }
}

/// The confirmation dialog itself.
class _CallConfirmationDialog extends StatelessWidget {
  final String phoneNumber;
  const _CallConfirmationDialog({required this.phoneNumber});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      contentPadding: const EdgeInsets.all(20),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Canaan.royal.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.phone_rounded,
                color: Canaan.royal, size: 32),
          ),
          const SizedBox(height: 16),
          Text(
            'Make a Phone Call?',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Canaan.ink),
          ),
          const SizedBox(height: 8),
          Text(
            'Do you want to call this phone number?',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
                fontSize: 14, color: Canaan.body),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Canaan.bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Canaan.border),
            ),
            child: Row(
              children: [
                const Icon(Icons.phone_rounded,
                    size: 20, color: Canaan.muted),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    phoneNumber,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Canaan.ink),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context, false),
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    side: const BorderSide(color: Canaan.border),
                  ),
                  child: Text('Cancel',
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          color: Canaan.muted)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context, true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Canaan.royal,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    elevation: 0,
                  ),
                  child: Text('Call',
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Opens the device's default phone/dialer with [phoneNumber] pre-filled.
/// Shows a platform-appropriate message if the dialer cannot be opened.
Future<void> _launchDialer(String phoneNumber,
    {required BuildContext context}) async {
  final uri = Uri.parse('tel:$phoneNumber');
  try {
    final ok = await launchUrl(uri, mode: LaunchMode.platformDefault);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Could not open phone dialer.',
            style: TextStyle(fontSize: 13),
          ),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Phone calls are not supported on this device.',
            style: TextStyle(fontSize: 13),
          ),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }
}

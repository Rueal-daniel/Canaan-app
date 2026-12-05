import 'package:flutter/material.dart';

import '../../services/language_service.dart';
import '../../widgets/admin_premium.dart';
import '../../widgets/prayer_request_board.dart';

/// Admin Dashboard → Prayer Request.
///
/// Full control: submit, view the shared feed, Reply / Edit Reply /
/// Delete Reply on any request, and delete any request.
class AdminPrayerRequestPage extends StatelessWidget {
  final String adminName;
  final int? focusRequestId;
  const AdminPrayerRequestPage({
    super.key,
    this.adminName = '',
    this.focusRequestId,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar('Prayer Request'),
      body: LangBuilder(
        builder: (_) => PrayerRequestBoard(
          role: 'admin',
          hintFullName: adminName,
          accent: Canaan.royal,
          focusRequestId: focusRequestId,
        ),
      ),
    );
  }
}

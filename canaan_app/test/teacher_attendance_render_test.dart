import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:canaan_app/config/supabase_config.dart';
import 'package:canaan_app/screens/admin/teacher_attendance.dart';
import 'package:canaan_app/widgets/admin_premium.dart';

void main() {
  testWidgets('teacher rows render for sub-junior tab', (tester) async {
    await Supabase.initialize(
      url: SupabaseConfig.supabaseUrl,
      anonKey: SupabaseConfig.supabaseAnonKey,
    );
    await tester.pumpWidget(
      const MaterialApp(home: TeacherAttendanceAdmin()),
    );
    // Allow real network queries to finish.
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    final tiles = find.byType(PersonTile);
    // ignore: avoid_print
    print('PERSONTILE COUNT: ${tiles.evaluate().length}');
    final stats = find.byType(StatCard);
    // ignore: avoid_print
    print('STATCARD COUNT: ${stats.evaluate().length}');
    expect(tiles.evaluate().length, greaterThan(0));
  });
}

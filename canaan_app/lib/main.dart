import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config/supabase_config.dart';
import 'screens/startup_gate.dart';
import 'services/android_notification_service.dart';

/// Global key to allow navigation from notification taps when the app
/// is launched from a closed state.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Android notifications before Supabase so that a
  // notification tap can be handled immediately.
  await AndroidNotificationService.instance.initialize();

  // Check if the app was launched from a notification tap.
  final details =
      await AndroidNotificationService.instance
          .flutterLocalNotificationsPlugin
          .getNotificationAppLaunchDetails();
  if (details != null && (details.didNotificationLaunchApp ?? false)) {
    // App was launched from a notification tap. The dashboards will
    // check for a pending notification via takePendingNotification().
    // Store a flag so dashboards know to look for one.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('canaan_launch_from_notif', true);
  }

  await Supabase.initialize(
    url: SupabaseConfig.supabaseUrl,
    publishableKey: SupabaseConfig.supabaseAnonKey,
  );

  runApp(const CanaanApp());
}

class CanaanApp extends StatelessWidget {
  const CanaanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Canaan Sunday School',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1565C0),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: const StartupGate(),
    );
  }
}

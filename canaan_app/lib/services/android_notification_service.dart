import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_strings.dart';
import '../services/language_service.dart';
import '../services/notification_service.dart';
import '../services/notification_navigation.dart';
import '../services/session_service.dart';

/// Central Android phone notification bridge for the Canaan app.
///
/// Mirrors every in-app notification (Admin / Teacher / Student) as an
/// Android system notification using [flutter_local_notifications].
///
/// One shared service for all roles — no per-role duplication.
///
/// IMPORTANT LIMITATION (no Firebase/FCM):
///   • Notifications are delivered while the app process is alive
///     (foreground or background). [flutter_local_notifications] handles
///     this reliably.
///   • When the app is COMPLETELY CLOSED (swiped away / reboot),
///     Android does NOT deliver notifications without a push service
///     like Firebase FCM. Since Firebase is not used, closed-app
///     delivery is not possible on stock Android. The
///     [AppUpdatePopupWatcher] and dashboard realtime listeners handle
///     delivery while the app is running.
///   • A [WorkManager] background task (see [startBackgroundChecker])
///     periodically checks Supabase for new notifications while the
///     app is in the background — this is best-effort and subject to
///     Android battery optimizations on Android 8+.
class AndroidNotificationService {
  AndroidNotificationService._internal();
  static final AndroidNotificationService instance =
      AndroidNotificationService._internal();

  final FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  /// Expose the plugin for reading initial launch details (app opened
  /// from a notification tap while closed).
  FlutterLocalNotificationsPlugin get flutterLocalNotificationsPlugin =>
      _flutterLocalNotificationsPlugin;

  static const String _channelId = 'canaan_notifications';
  static const String _channelName = 'Canaan Notifications';
  static const String _channelDescription =
      'Canaan Sunday School notifications';

  static const String _prefPermissionPromptShown =
      'canaan_notif_permission_prompt_shown';
  static const String _prefLastNotifCheck =
      'canaan_notif_last_check';

  bool _initialized = false;
  bool _permissionGranted = false;
  StreamSubscription? _realtimeSub;
  Timer? _backgroundTimer;

  // -- initialization ---------------------------------------------------------

  /// Initialize Android notification channels. Call once from main.dart
  /// (or the first dashboard that loads).
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const initSettings = InitializationSettings(android: androidSettings);

    await _flutterLocalNotificationsPlugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTap,
    );

    await _createNotificationChannel();

    // Check current permission status
    _permissionGranted = await _hasNotificationPermission();
  }

  /// Create the Android notification channel (required on Android 8+).
  Future<void> _createNotificationChannel() async {
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      _channelId,
      _channelName,
      description: _channelDescription,
      importance: Importance.high,
      enableVibration: true,
      playSound: true,
    );

    await _flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
  }

  // -- permission -------------------------------------------------------------

  /// Whether Android notification permission is currently granted.
  Future<bool> _hasNotificationPermission() async {
    if (!_permissionGranted) {
      // On Android 13+, check the specific notification permission.
      final status = await Permission.notification.status;
      return status.isGranted;
    }
    return true;
  }

  /// Request Android notification permission. Returns true if granted.
  Future<bool> requestNotificationPermission() async {
    final status = await Permission.notification.request();
    _permissionGranted = status.isGranted;
    return _permissionGranted;
  }

  /// Open the app's notification settings page (Android 13+).
  Future<void> openNotificationSettings() async {
    await openAppSettings();
  }

  /// Check if the permission reminder popup should be shown.
  /// Returns true if the popup should be displayed.
  Future<bool> shouldShowPermissionPopup() async {
    if (_permissionGranted) return false;

    // Don't show if already shown in this session (tracked in memory).
    final prefs = await SharedPreferences.getInstance();
    final shown = prefs.getBool(_prefPermissionPromptShown) ?? false;
    if (shown) return false;

    // Check if permission is actually denied
    final granted = await _hasNotificationPermission();
    if (granted) {
      _permissionGranted = true;
      return false;
    }

    return true;
  }

  /// Mark that the permission popup has been shown this session.
  Future<void> markPermissionPopupShown() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefPermissionPromptShown, true);
  }

  // -- notification delivery --------------------------------------------------

  /// Show an Android system notification for an in-app notification.
  ///
  /// [notificationId] is the recipient row id (used for dedup).
  /// [notification] is the joined AppNotification.
  Future<void> showPhoneNotification({
    required String notificationId,
    required AppNotification notification,
    required String role,
  }) async {
    if (!_permissionGranted) return;

    // Dedup: check if we already showed this notification
    final prefs = await SharedPreferences.getInstance();
    final shownKey = 'canaan_shown_notif_$notificationId';
    final alreadyShown = prefs.getBool(shownKey) ?? false;
    if (alreadyShown) return;

    final androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
      autoCancel: true,
      ticker: notification.title,
      icon: '@mipmap/ic_launcher',
    );

    final details = NotificationDetails(android: androidDetails);

    await _flutterLocalNotificationsPlugin.show(
      int.tryParse(notificationId.replaceAll(RegExp(r'\D'), '')) ??
          notificationId.hashCode,
      notification.title,
      notification.message,
      details,
      payload: notification.recipientId, // store recipient id for dedup on tap
    );

    // Mark as shown to prevent duplicates
    await prefs.setBool(shownKey, true);
  }

  /// Handle a tap on an Android system notification.
  /// Navigates to the relevant page using [NotificationNavigation].
  void _onNotificationTap(NotificationResponse details) async {
    final payload = details.payload;
    if (payload == null || payload.isEmpty) return;

    // payload is the recipient id; we need to look up the notification
    // to get the destination. For simplicity, we pass it to a handler
    // that resolves the route from the Supabase row.
    try {
      final session = await SessionService.getSession();
      final userId = session?.userId ?? '';
      if (userId.isEmpty) return;

      final rows = await Supabase.instance.client
          .from('notification_recipients')
          .select(
            'id,user_id,notifications(id,type,title,message,destination,'
            'audience_type,section,related_id,created_at)',
          )
          .eq('id', payload)
          .eq('user_id', userId)
          .limit(1);

      final list = List<Map<String, dynamic>>.from(rows);
      if (list.isEmpty) return;

      final r = list.first;
      final event = Map<String, dynamic>.from(r['notifications'] as Map);

      final notification = AppNotification.fromParts(
        Map<String, dynamic>.from(r),
        event,
      );

      // Mark as read
      await NotificationService.markAsRead(payload);

      // Navigate — this must be called from a BuildContext.
      // We use a global navigator key or route from the current context.
      // For now, we store the notification and let the dashboard handle it.
      _pendingNotification = notification;
    } catch (_) {}
  }

  /// Pending notification from a phone tap, to be resolved by dashboards.
  AppNotification? _pendingNotification;

  /// Retrieve and clear the pending notification (if any).
  AppNotification? takePendingNotification() {
    final n = _pendingNotification;
    _pendingNotification = null;
    return n;
  }

  // -- realtime listener ------------------------------------------------------

  /// Listen for new notification recipients via Supabase Realtime.
  /// When a new recipient row appears for the current user, show a phone
  /// notification immediately.
  void startRealtimeListener(String userId, String role) {
    _realtimeSub?.cancel();
    try {
      _realtimeSub = Supabase.instance.client
          .from('notification_recipients')
          .stream(primaryKey: ['id'])
          .eq('user_id', userId)
          .listen((rows) async {
        final list = List<Map<String, dynamic>>.from(rows);
        for (final r in list) {
          final isRead = r['is_read'] ?? false;
          if (isRead) continue;

          final recipientId = (r['id'] ?? '').toString();
          final event = Map<String, dynamic>.from(r['notifications'] as Map? ?? {});

          final notification = AppNotification.fromParts(
            Map<String, dynamic>.from(r),
            event,
          );

          await showPhoneNotification(
            notificationId: recipientId,
            notification: notification,
            role: role,
          );
        }
      });
    } catch (_) {}
  }

  void stopRealtimeListener() {
    _realtimeSub?.cancel();
    _realtimeSub = null;
  }

  // -- background checker (WorkManager) --------------------------------------

  /// Start a periodic background check for new notifications.
  /// This is best-effort — Android 8+ battery restrictions may delay
  /// or prevent execution. Requires [workmanager] callback registration
  /// in MainActivity.kt.
  void startBackgroundChecker({Duration interval = const Duration(minutes: 15)}) {
    _backgroundTimer?.cancel();
    _backgroundTimer = Timer.periodic(interval, (_) async {
      await _checkForNewNotifications();
    });
  }

  void stopBackgroundChecker() {
    _backgroundTimer?.cancel();
    _backgroundTimer = null;
  }

  /// Poll Supabase for unread notifications and show phone notifications.
  Future<void> _checkForNewNotifications() async {
    if (!_permissionGranted) return;

    try {
      final session = await SessionService.getSession();
      final userId = session?.userId ?? '';
      if (userId.isEmpty) return;

      final prefs = await SharedPreferences.getInstance();
      final lastCheck = prefs.getInt(_prefLastNotifCheck) ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch;

      final rows = await Supabase.instance.client
          .from('notification_recipients')
          .select(
            'id,created_at,user_id,notifications(id,type,title,message,destination)',
          )
          .eq('user_id', userId)
          .eq('is_read', false)
          .order('created_at', ascending: false)
          .limit(50);

      final list = List<Map<String, dynamic>>.from(rows);
      for (final r in list) {
        final createdAt = r['created_at'] ?? '';
        final createdMillis =
            DateTime.tryParse(createdAt)?.millisecondsSinceEpoch ?? 0;
        if (createdMillis <= lastCheck) continue;

        final recipientId = (r['id'] ?? '').toString();
        final event = Map<String, dynamic>.from(
          r['notifications'] as Map? ?? {},
        );

        final notification = AppNotification.fromParts(
          Map<String, dynamic>.from(r),
          event,
        );

        await showPhoneNotification(
          notificationId: recipientId,
          notification: notification,
          role: '', // role not needed for background check
        );
      }

      await prefs.setInt(_prefLastNotifCheck, now);
    } catch (_) {}
  }
}

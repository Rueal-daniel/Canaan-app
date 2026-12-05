import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_update_service.dart';

/// Centralized version service used by all dashboards (Admin / Teacher /
/// Student). Reads the ACTUAL installed application version from the
/// device package (never hardcoded, never from Supabase) and compares
/// it against the published version in Supabase.
///
/// All three dashboards must use this single service so the sidebar
/// footer and update-popup logic always agree.
class VersionService {
  VersionService._internal();
  static final VersionService instance = VersionService._internal();

  static const MethodChannel _channel = MethodChannel('canaan_app/update');

  // -- installed version (from device package, never hardcoded) -----------

  /// Installed version name (e.g. "1.5.0"). Null on non-Android / failure.
  static Future<String?> installedVersionName() async {
    if (kIsWeb) return null;
    try {
      final info = await PackageInfo.fromPlatform();
      return info.version.isEmpty ? null : info.version;
    } catch (_) {
      return null;
    }
  }

  /// Installed version code (e.g. 5). Null on non-Android / failure.
  ///
  /// On Android uses the existing MethodChannel (`getVersionCode`) from
  /// [MainActivity.kt]. On web falls back to [PackageInfo.buildNumber].
  static Future<int?> installedVersionCode() async {
    if (kIsWeb) {
      try {
        final info = await PackageInfo.fromPlatform();
        final code = int.tryParse(info.buildNumber);
        return code;
      } catch (_) {
        return null;
      }
    }
    if (!Platform.isAndroid) return null;
    try {
      final code = await _channel.invokeMethod<int>('getVersionCode');
      return code;
    } catch (_) {
      return null;
    }
  }

  /// Refresh cached installed version info. Call this when the app
  /// returns to the foreground after the Android package installer
  /// (install completed or cancelled) so the next comparison uses the
  /// real installed version.
  static Future<void> refresh() async {
    // Both PackageInfo and the MethodChannel read live from the
    // installed package — no cache to clear. Force a re-read.
    await installedVersionName();
    await installedVersionCode();
  }

  // -- published version (from Supabase app_updates table) ---------------

  /// The active published update: highest-versionCode published row.
  static Future<AppUpdate?> fetchPublishedVersion() async {
    return AppUpdateService.fetchActiveUpdate();
  }

  /// True ONLY when published versionCode > installed versionCode.
  static Future<bool> isUpdateRequired() async {
    final installed = await installedVersionCode();
    final published = await fetchPublishedVersion();
    if (installed == null || published == null) return false;
    return published.versionCode > installed;
  }

  /// Compare installed vs published version codes.
  /// Returns:
  ///   1  → published > installed (update needed)
  ///   0  → published == installed (up to date)
  ///  -1  → published < installed (downgraded / sideloaded)
  ///   null → unable to determine
  static Future<int?> compareVersionCodes() async {
    final installed = await installedVersionCode();
    final published = await fetchPublishedVersion();
    if (installed == null || published == null) return null;
    if (published.versionCode > installed) return 1;
    if (published.versionCode < installed) return -1;
    return 0;
  }

  /// Formatted sidebar footer text: "Canaan Sunday School · v1.5.0 (5)"
  static Future<String> sidebarFooterText() async {
    final name = await installedVersionName();
    final code = await installedVersionCode();
    final vName = name ?? '1.1.0';
    final vCode = code ?? 0;
    return 'Canaan Sunday School · v$vName ($vCode)';
  }

  // -- persisted last-known version (for startup comparison) ------------

  static const _kLastKnownCode = 'canaan_version_last_known_code';
  static const _kLastKnownName = 'canaan_version_last_known_name';

  /// Read the last-known installed version from SharedPreferences.
  static Future<({int? code, String? name})> getLastKnownVersion() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (
        code: prefs.getInt(_kLastKnownCode),
        name: prefs.getString(_kLastKnownName),
      );
    } catch (_) {
      return (code: null, name: null);
    }
  }

  /// Persist the current installed version to SharedPreferences.
  static Future<void> saveLastKnownVersion({
    required int code,
    required String name,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kLastKnownCode, code);
      await prefs.setString(_kLastKnownName, name);
    } catch (_) {}
  }
}

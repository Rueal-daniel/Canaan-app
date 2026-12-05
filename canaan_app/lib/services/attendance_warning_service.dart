import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'attendance_report_service.dart';
import 'notification_service.dart';

// =========================================================================
// Warning model
// =========================================================================

/// One computed warning for a student.
class AttendanceWarning {
  final String studentId;
  final String fullName;
  final String section;
  final String? teacherName;
  final String? photoUrl;
  final int consecutiveAbsences;
  final double attendancePercent;
  final String? lastAttendanceDate;
  final String category;
  final String reason;
  final DateTime warningDate;

  /// Stored follow-up state (loaded separately).
  String followUpStatus;
  final String? followUpNote;

  AttendanceWarning({
    required this.studentId,
    required this.fullName,
    required this.section,
    this.teacherName,
    this.photoUrl,
    required this.consecutiveAbsences,
    required this.attendancePercent,
    this.lastAttendanceDate,
    required this.category,
    required this.reason,
    required this.warningDate,
    this.followUpStatus = 'pending',
    this.followUpNote,
  });

  String get categoryLabel {
    switch (category) {
      case 'reminder':
        return 'Attendance Reminder';
      case 'warning':
        return 'Important Warning';
      case 'followup':
        return 'Follow-up Required';
      case 'low_attendance':
        return 'Low Attendance Alert';
      default:
        return category;
    }
  }

  Color get categoryColor {
    switch (category) {
      case 'reminder':
        return const Color(0xFFF59E0B); // amber
      case 'warning':
        return const Color(0xFFEF4444); // red
      case 'followup':
        return const Color(0xFFB45309); // dark orange
      case 'low_attendance':
        return const Color(0xFF6366F1); // indigo
      default:
        return const Color(0xFF1565C0);
    }
  }

  String get followUpStatusLabel {
    switch (followUpStatus) {
      case 'pending':
        return 'Pending';
      case 'parent_contacted':
        return 'Parent Contacted';
      case 'completed':
        return 'Follow-up Completed';
      default:
        return 'Pending';
    }
  }

  Color get followUpStatusColor {
    switch (followUpStatus) {
      case 'pending':
        return const Color(0xFFF59E0B);
      case 'parent_contacted':
        return const Color(0xFF3B82F6);
      case 'completed':
        return const Color(0xFF22C55E);
      default:
        return const Color(0xFFF59E0B);
    }
  }
}

// =========================================================================
// Attendance Warning Service
// =========================================================================

/// Automatically identifies students who are repeatedly absent from
/// Saturday Sunday School and generates warnings for their teachers
/// and Admin.
///
/// Warning computation is done on-the-fly from `attendance_reports`
/// (status = 'approved'). No attendance data is duplicated — only
/// follow-up status and notes are stored in `attendance_warnings`.
class AttendanceWarningService {
  static SupabaseClient get _client => Supabase.instance.client;

  // -- configurable thresholds ----------------------------------------------

  static const int consecutiveReminder = 2; // absent 2 Saturdays
  static const int consecutiveWarning = 3; // absent 3 Saturdays
  static const int consecutiveFollowUp = 4; // absent 4 Saturdays
  static const double lowAttendanceThreshold = 60.0; // percent

  // -- warning categories ---------------------------------------------------

  static const categoryReminder = 'reminder';
  static const categoryWarning = 'warning';
  static const categoryFollowUp = 'followup';
  static const categoryLowAttendance = 'low_attendance';

  // -- follow-up statuses ---------------------------------------------------

  static const followUpPending = 'pending';
  static const followUpParentContacted = 'parent_contacted';
  static const followUpCompleted = 'completed';

  static String _norm(String? v) => (v ?? '').trim().toLowerCase();

  static int _severity(String category) {
    switch (category) {
      case categoryFollowUp:
        return 4;
      case categoryWarning:
        return 3;
      case categoryReminder:
        return 2;
      case categoryLowAttendance:
        return 1;
      default:
        return 0;
    }
  }

  /// Compute all warnings for all students across all sections.
  static Future<List<AttendanceWarning>> computeAllWarnings() async {
    final warnings = <AttendanceWarning>[];
    try {
      // All approved reports, newest first
      final reports = await _client
          .from('attendance_reports')
          .select('id,date,section,students,status')
          .eq('status', AttendanceReportService.approved)
          .order('date', ascending: false);

      // All students (for name → id/section/teacher/photo lookup)
      final studentsRes = await _client
          .from('students')
          .select('id,full_name,section,teacher_name,photo_url');

      final allStudents = List<Map<String, dynamic>>.from(studentsRes);
      final byName = <String, Map<String, dynamic>>{};
      for (final s in allStudents) {
        final name = _norm(s['full_name']);
        if (name.isNotEmpty) byName[name] = s;
      }

      // Build per-student attendance records: date → status
      final attByName = <String, List<Map<String, dynamic>>>{};
      for (final rep in reports) {
        final map = Map<String, dynamic>.from(rep);
        final date = (map['date'] ?? '').toString();
        final students = map['students'];
        if (students is! List || date.isEmpty) continue;
        for (final s in students) {
          if (s is! Map) continue;
          final name = _norm(s['name']?.toString());
          if (name.isEmpty) continue;
          final status = _norm(s['status']?.toString());
          attByName.putIfAbsent(name, () => []).add({
            'date': date,
            'status': status,
          });
        }
      }

      // Evaluate each student
      for (final entry in attByName.entries) {
        final name = entry.key;
        final records = entry.value;
        final studentInfo = byName[name];
        if (studentInfo == null) continue;

        final studentId = (studentInfo['id'] ?? '').toString();
        final section = (studentInfo['section'] ?? '').toString();
        final teacherName = (studentInfo['teacher_name'] ?? '').toString();
        final photoUrl = (studentInfo['photo_url'] ?? '').toString();
        if (studentId.isEmpty) continue;

        // Sort records by date ascending
        records.sort((a, b) {
          final da = (a['date'] ?? '').toString();
          final db = (b['date'] ?? '').toString();
          return da.compareTo(db);
        });

        // Consecutive absences: count trailing absent sessions
        int consecutiveAbsent = 0;
        for (var i = records.length - 1; i >= 0; i--) {
          final st = records[i]['status'] as String?;
          if (st == 'absent') {
            consecutiveAbsent++;
          } else {
            break;
          }
        }

        // Attendance percentage: present / total
        var present = 0;
        for (final r in records) {
          final st = r['status'] as String?;
          if (st == 'present' || st == 'late') present++;
        }
        final total = records.length;
        final percent = total == 0 ? 0.0 : present * 100 / total;

        // Last attendance date (most recent record)
        final lastDate = records.isNotEmpty
            ? (records.last['date'] ?? '').toString()
            : null;

        // Determine warning category
        String? warningCategory;
        String reason;
        final fullName = (studentInfo['full_name'] ?? '').toString();
        if (consecutiveAbsent >= consecutiveFollowUp) {
          warningCategory = categoryFollowUp;
          reason =
              '$fullName has been absent for $consecutiveAbsent consecutive Saturdays.';
        } else if (consecutiveAbsent >= consecutiveWarning) {
          warningCategory = categoryWarning;
          reason =
              '$fullName has been absent for $consecutiveAbsent consecutive Saturdays.';
        } else if (consecutiveAbsent >= consecutiveReminder) {
          warningCategory = categoryReminder;
          reason =
              '$fullName has been absent for $consecutiveAbsent consecutive Saturdays.';
        } else if (percent < lowAttendanceThreshold && total >= 3) {
          warningCategory = categoryLowAttendance;
          reason =
              '$fullName attendance is ${percent.toStringAsFixed(0)}% (below 60%).';
        } else {
          continue; // no warning
        }

        warnings.add(AttendanceWarning(
          studentId: studentId,
          fullName: fullName,
          section: section,
          teacherName: teacherName.isEmpty ? null : teacherName,
          photoUrl: photoUrl.isEmpty ? null : photoUrl,
          consecutiveAbsences: consecutiveAbsent,
          attendancePercent: percent,
          lastAttendanceDate: lastDate?.isEmpty == true ? null : lastDate,
          category: warningCategory,
          reason: reason,
          warningDate: DateTime.now(),
        ));
      }

      // Sort: most severe first, then by consecutive absences descending
      warnings.sort((a, b) {
        final sevA = _severity(a.category);
        final sevB = _severity(b.category);
        if (sevA != sevB) return sevB.compareTo(sevA);
        return b.consecutiveAbsences.compareTo(a.consecutiveAbsences);
      });
    } catch (_) {}
    return warnings;
  }

  // -- follow-up persistence ------------------------------------------------

  static Future<Map<String, dynamic>?> loadFollowUp(
    String studentId,
    String warningType,
  ) async {
    if (studentId.isEmpty) return null;
    try {
      final row = await _client
          .from('attendance_warnings')
          .select('*')
          .eq('student_id', studentId)
          .eq('warning_type', warningType)
          .maybeSingle();
      return row == null ? null : Map<String, dynamic>.from(row);
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveFollowUp({
    required String studentId,
    required String warningType,
    required String followUpStatus,
    String? followUpNote,
  }) async {
    if (studentId.isEmpty) return;
    try {
      final now = DateTime.now().toIso8601String();
      await _client.from('attendance_warnings').upsert(
        {
          'student_id': studentId,
          'warning_type': warningType,
          'follow_up_status': followUpStatus,
          'follow_up_note': followUpNote?.trim(),
          'updated_at': now,
        },
        onConflict: 'student_id,warning_type',
      );
    } catch (_) {}
  }

  static Future<void> completeFollowUp({
    required String studentId,
    required String warningType,
    String? note,
  }) async {
    await saveFollowUp(
      studentId: studentId,
      warningType: warningType,
      followUpStatus: followUpCompleted,
      followUpNote: note,
    );
  }

  static Future<String> _resolveTeacherId(
      String studentId, String section) async {
    try {
      final row = await _client
          .from('students')
          .select('teacher_name')
          .eq('id', studentId)
          .maybeSingle();
      if (row == null) return '';
      final tName = (row['teacher_name'] ?? '').toString().trim();
      if (tName.isEmpty) return '';
      var tQuery = _client.from('teachers').select('id').eq('full_name', tName);
      if (section.isNotEmpty) {
        tQuery = tQuery.eq('section', section);
      }
      final t = await tQuery.limit(1).maybeSingle();
      return (t?['id'] ?? '').toString();
    } catch (_) {
      return '';
    }
  }

  static Future<void> _ensureFollowUpRecord(
      String studentId, String warningType) async {
    try {
      final existing = await loadFollowUp(studentId, warningType);
      if (existing == null) {
        await saveFollowUp(
          studentId: studentId,
          warningType: warningType,
          followUpStatus: followUpPending,
          followUpNote: null,
        );
      }
    } catch (_) {}
  }

  /// Publish attendance warning notifications for a list of warnings.
  ///
  /// A notification is sent only once per (student, category): if a
  /// follow-up record already exists for this (student_id, category), the
  /// warning has already been notified and is skipped. This prevents the
  /// same warning from re-notifying on every attendance save/approve.
  /// A new escalation (e.g. reminder → warning) uses a different category,
  /// so no record exists yet and a fresh notification is sent.
  static Future<void> publishNotifications(
      List<AttendanceWarning> warnings) async {
    for (final w in warnings) {
      try {
        // Skip warnings already notified at this category level.
        final existing = await loadFollowUp(w.studentId, w.category);
        if (existing != null) continue;

        final teacherId = await _resolveTeacherId(w.studentId, w.section);

        // Notify Admin
        await NotificationService.publish(
          type: NotificationService.typeAttendance,
          title: 'Student Attendance Warning',
          message: w.reason,
          relatedId: 'attendance_warning:${w.category}:${w.studentId}',
          destination: NotificationService.destAttendanceWarnings,
          audience: NotificationService.audienceAdmins,
        );

        // Notify the assigned teacher if one exists
        if (teacherId.isNotEmpty) {
          await NotificationService.publish(
            type: NotificationService.typeAttendance,
            title: 'Student Attendance Warning',
            message: w.reason,
            relatedId:
                'attendance_warning:${w.category}:${w.studentId}:teacher',
            destination: NotificationService.destAttendanceWarnings,
            audience: NotificationService.audienceIndividual,
            userId: teacherId,
            section: w.section.isEmpty ? null : w.section,
          );
        }

        // Mark this warning as notified so it won't re-notify on recompute.
        await saveFollowUp(
          studentId: w.studentId,
          warningType: w.category,
          followUpStatus: followUpPending,
          followUpNote: null,
        );
      } catch (_) {}
    }
  }
}

// =========================================================================
// Public entry points
// =========================================================================

/// Call this whenever an attendance report is approved, rejected, or
/// corrected. Recomputes all warnings and publishes notifications for
/// any that meet thresholds.
Future<void> recomputeAndNotifyAttendanceWarnings() async {
  final warnings = await AttendanceWarningService.computeAllWarnings();
  await AttendanceWarningService.publishNotifications(warnings);
}

/// Call this when a student returns (marked Present). The consecutive
/// absence count resets automatically on the next computation because
/// trailing absent sessions are recalculated from the latest reports.
Future<void> onStudentMarkedPresent({
  required String studentId,
  required String section,
  required String date,
}) async {
  await recomputeAndNotifyAttendanceWarnings();
}

import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_service.dart';
import 'session_service.dart';

/// Weekly Teacher Rotation service for the Canaan app.
///
/// Backed by the `weekly_teacher_assignments` table (see
/// `supabase/weekly_teacher_assignments.sql` — run once in Supabase).
///
/// Admin creates / edits / deletes assignments. Teachers only ever read
/// their own rows (RLS + app-layer teacher_id filter).
///
/// Every public method is defensive: if the table has not been created yet
/// the call returns an empty/safe result so existing features never break.
class WeeklyTeacherAssignmentService {
  static SupabaseClient get _client => Supabase.instance.client;

  static const _table = 'weekly_teacher_assignments';
  static const _teachersTable = 'teachers';

  // -- assignment status (computed client-side, not stored) ------------------
  static const statusUpcoming = 'upcoming';
  static const statusPrevious = 'previous';

  // -- identity -------------------------------------------------------------
  static Future<String> currentAdminId() async {
    try {
      final session = await SessionService.getSession();
      if (session != null && session.role == UserRole.admin.name) {
        return session.userId;
      }
    } catch (_) {}
    return '';
  }

  // -- parsing helpers ------------------------------------------------------
  static DateTime parseDate(dynamic v) {
    if (v == null) return DateTime.now();
    final s = v.toString();
    try {
      if (s.length >= 10) {
        return DateTime.parse(s.substring(0, 10));
      }
    } catch (_) {}
    return DateTime.now();
  }

  static DateTime parseDateTime(dynamic v) {
    if (v == null) return DateTime.now();
    try {
      return DateTime.parse(v.toString());
    } catch (_) {
      return DateTime.now();
    }
  }

  static String dateOnly(DateTime d) {
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  static String prettyDate(DateTime d) {
    const weekdays = [
      'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
    ];
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return '${weekdays[d.weekday - 1]}, ${months[d.month - 1]} ${d.day}, ${d.year}';
  }

  static String shortDate(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  static bool isSaturday(DateTime d) {
    // DateTime.weekday: Monday=1 ... Sunday=7, Saturday=6
    return d.weekday == 6;
  }

  // -- reads ----------------------------------------------------------------
  /// All assignments, newest first. Optional section / teacher / date filters.
  static Future<List<Assignment>> fetchAssignments({
    String? section,
    String? teacherId,
    DateTime? fromDate,
    DateTime? toDate,
  }) async {
    try {
      var query = _client.from(_table).select('*');
      if (section != null && section.isNotEmpty) {
        query = query.eq('section', section);
      }
      if (teacherId != null && teacherId.isNotEmpty) {
        query = query.eq('teacher_id', teacherId);
      }
      if (fromDate != null) {
        query = query.gte('assignment_date', dateOnly(fromDate));
      }
      if (toDate != null) {
        query = query.lte('assignment_date', dateOnly(toDate));
      }
      final rows = await query.order('assignment_date', ascending: true);
      return (rows as List)
          .map((e) => Assignment.fromMap(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Assignments for one teacher (used by the Teacher Dashboard).
  static Future<List<Assignment>> fetchMyAssignments(String teacherId) async {
    if (teacherId.isEmpty) return [];
    return fetchAssignments(teacherId: teacherId);
  }

  /// A single assignment by id.
  static Future<Assignment?> fetchById(String id) async {
    if (id.isEmpty) return null;
    try {
      final row = await _client
          .from(_table)
          .select('*')
          .eq('id', id)
          .maybeSingle();
      if (row == null) return null;
      return Assignment.fromMap(Map<String, dynamic>.from(row));
    } catch (_) {
      return null;
    }
  }

  /// The assignment (if any) for a section on a specific date.
  static Future<Assignment?> fetchForSectionDate({
    required String section,
    required DateTime date,
  }) async {
    try {
      final row = await _client
          .from(_table)
          .select('*')
          .eq('section', section)
          .eq('assignment_date', dateOnly(date))
          .maybeSingle();
      if (row == null) return null;
      return Assignment.fromMap(Map<String, dynamic>.from(row));
    } catch (_) {
      return null;
    }
  }

  /// All teachers belonging to a section (active first, then others),
  /// ordered by name. Used to populate the Admin teacher dropdown.
  static Future<List<Map<String, dynamic>>> teachersInSection(
      String section) async {
    try {
      final rows = await _client
          .from(_teachersTable)
          .select('id, full_name, status')
          .eq('section', section)
          .order('full_name');
      return List<Map<String, dynamic>>.from(rows);
    } catch (_) {
      return [];
    }
  }

  /// Suggest the next teacher for a section on a given date, based on the
  /// previous assignment for that section. Admin always has the final choice.
  /// Returns null when there is no eligible alternative teacher.
  static Future<Map<String, dynamic>?> suggestNextTeacher({
    required String section,
    required DateTime assignmentDate,
  }) async {
    try {
      final result = await _client.rpc('suggest_next_teacher', params: {
        'p_section': section,
        'p_assignment_date': dateOnly(assignmentDate),
      });
      final list = List<Map<String, dynamic>>.from(result);
      if (list.isEmpty) return null;
      return list.first;
    } catch (_) {
      return _suggestNextTeacherFallback(section, assignmentDate);
    }
  }

  static Future<Map<String, dynamic>?> _suggestNextTeacherFallback(
      String section, DateTime assignmentDate) async {
    try {
      final past = await _client
          .from(_table)
          .select('teacher_id')
          .eq('section', section)
          .lt('assignment_date', dateOnly(assignmentDate))
          .order('assignment_date', ascending: false)
          .limit(1);
      String? lastId;
      if (past.isNotEmpty) {
        lastId = (past.first['teacher_id'] ?? '').toString();
      }
      final teachers = await _client
          .from(_teachersTable)
          .select('id, full_name, status')
          .eq('section', section)
          .order('full_name');
      final list = List<Map<String, dynamic>>.from(teachers);
      for (final t in list) {
        final tid = (t['id'] ?? '').toString();
        if (tid.isNotEmpty && tid != lastId) {
          return {'teacher_id': tid, 'teacher_name': (t['full_name'] ?? '').toString()};
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // -- writes ---------------------------------------------------------------
  /// Validate that the proposed assignment is allowed:
  ///  - date must be a Saturday
  ///  - teacher must belong to the selected section
  ///  - no existing assignment for the same section + date (unless [exceptId])
  static Future<({bool ok, String? error})> validateAssignment({
    required String section,
    required String teacherId,
    required DateTime assignmentDate,
    String? exceptId,
  }) async {
    if (section.isEmpty) {
      return (ok: false, error: 'Please select a section.');
    }
    if (teacherId.isEmpty) {
      return (ok: false, error: 'Please select a teacher.');
    }
    if (!isSaturday(assignmentDate)) {
      return (ok: false, error: 'Assignments are only allowed for Saturdays.');
    }

    // Teacher must belong to the selected section and be active.
    try {
      final t = await _client
          .from(_teachersTable)
          .select('id, section, status')
          .eq('id', teacherId)
          .maybeSingle();
      if (t == null) {
        return (ok: false, error: 'Selected teacher no longer exists.');
      }
      final tSection = (t['section'] ?? '').toString().trim().toLowerCase();
      final want = section.trim().toLowerCase();
      if (tSection.isEmpty || tSection != want) {
        return (ok: false, error: 'This teacher is not assigned to the $want section.');
      }
      final status = (t['status'] ?? 'active').toString();
      if (status.trim().toLowerCase() != 'active') {
        return (ok: false, error: 'This teacher is suspended or inactive.');
      }
    } catch (_) {
      return (ok: false, error: 'Could not verify the teacher. Please try again.');
    }

    // No duplicate section + date (except when editing the same row).
    try {
      var q = _client
          .from(_table)
          .select('id')
          .eq('section', section)
          .eq('assignment_date', dateOnly(assignmentDate));
      if (exceptId != null && exceptId.isNotEmpty) {
        q = q.neq('id', exceptId);
      }
      final rows = await q;
      if ((rows as List).isNotEmpty) {
        return (ok: false,
            error: 'A teacher is already assigned to this section on that Saturday.');
      }
    } catch (_) {
      return (ok: false, error: 'Could not check for duplicate assignments.');
    }

    return (ok: true, error: null);
  }

  /// Create a new assignment. Returns {id, error} — id on success, error on failure.
  static Future<({String? id, String? error})> createAssignment({
    required String teacherId,
    required String teacherName,
    required String section,
    required DateTime assignmentDate,
    String? instructions,
    required String assignedBy,
  }) async {
    final check = await validateAssignment(
      section: section,
      teacherId: teacherId,
      assignmentDate: assignmentDate,
    );
    if (!check.ok!) return (id: null, error: check.error);

    try {
      final created = await _client
          .from(_table)
          .insert({
            'teacher_id': teacherId,
            'teacher_name': teacherName,
            'section': section,
            'assignment_date': dateOnly(assignmentDate),
            'instructions': instructions,
            'assigned_by': assignedBy.isEmpty ? null : assignedBy,
          })
          .select('id')
          .single();
      final id = (created['id'] ?? '').toString();
      return id.isEmpty ? (id: null, error: 'Could not assign teacher.') : (id: id, error: null);
    } catch (e) {
      return (id: null, error: 'Database error: ${e.toString()}');
    }
  }

  /// Update an existing assignment. Returns true on success.
  static Future<bool> updateAssignment({
    required String id,
    required String teacherId,
    required String teacherName,
    required String section,
    required DateTime assignmentDate,
    String? instructions,
  }) async {
    final check = await validateAssignment(
      section: section,
      teacherId: teacherId,
      assignmentDate: assignmentDate,
      exceptId: id,
    );
    if (!check.ok!) return false;

    try {
      await _client
          .from(_table)
          .update({
            'teacher_id': teacherId,
            'teacher_name': teacherName,
            'section': section,
            'assignment_date': dateOnly(assignmentDate),
            'instructions': instructions,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', id);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Delete an assignment. Returns true on success.
  static Future<bool> deleteAssignment(String id) async {
    if (id.isEmpty) return false;
    try {
      await _client.from(_table).delete().eq('id', id);
      return true;
    } catch (_) {
      return false;
    }
  }

  // -- realtime -------------------------------------------------------------
  /// Stream of all assignments (Admin view). Emits whenever the table changes.
  static Stream<List<Assignment>> watchAllAssignments() {
    try {
      return _client
          .from(_table)
          .stream(primaryKey: ['id'])
          .order('assignment_date', ascending: true)
          .map((rows) {
        return (rows as List)
            .map((e) => Assignment.fromMap(Map<String, dynamic>.from(e)))
            .toList();
      });
    } catch (_) {
      return const Stream.empty();
    }
  }

  /// Stream of assignments for one teacher (Teacher Dashboard live updates).
  static Stream<List<Assignment>> watchMyAssignments(String teacherId) {
    if (teacherId.isEmpty) return const Stream.empty();
    try {
      return _client
          .from(_table)
          .stream(primaryKey: ['id'])
          .eq('teacher_id', teacherId)
          .order('assignment_date', ascending: true)
          .map((rows) {
        return (rows as List)
            .map((e) => Assignment.fromMap(Map<String, dynamic>.from(e)))
            .toList();
      });
    } catch (_) {
      return const Stream.empty();
    }
  }
}

/// One weekly teacher assignment.
class Assignment {
  final String id;
  final String teacherId;
  final String teacherName;
  final String section;
  final DateTime assignmentDate; // date-only, stored as DATE
  final String? instructions;
  final String? assignedBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  Assignment({
    required this.id,
    required this.teacherId,
    required this.teacherName,
    required this.section,
    required this.assignmentDate,
    this.instructions,
    this.assignedBy,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Assignment.fromMap(Map<String, dynamic> m) {
    return Assignment(
      id: (m['id'] ?? '').toString(),
      teacherId: (m['teacher_id'] ?? '').toString(),
      teacherName: (m['teacher_name'] ?? '').toString(),
      section: (m['section'] ?? '').toString(),
      assignmentDate: WeeklyTeacherAssignmentService.parseDate(m['assignment_date']),
      instructions: m['instructions']?.toString(),
      assignedBy: (m['assigned_by'] ?? '').toString(),
      createdAt: WeeklyTeacherAssignmentService.parseDateTime(m['created_at']),
      updatedAt: WeeklyTeacherAssignmentService.parseDateTime(m['updated_at']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'teacher_id': teacherId,
      'teacher_name': teacherName,
      'section': section,
      'assignment_date': WeeklyTeacherAssignmentService.dateOnly(assignmentDate),
      'instructions': instructions,
      'assigned_by': assignedBy,
      'updated_at': DateTime.now().toIso8601String(),
    };
  }

  /// Whether this assignment is for a Saturday in the future (relative
  /// to today, date-only comparison).
  bool get isUpcoming {
    final today = DateTime.now();
    final assignmentOnly =
        DateTime(assignmentDate.year, assignmentDate.month, assignmentDate.day);
    final todayOnly = DateTime(today.year, today.month, today.day);
    return assignmentOnly.isAfter(todayOnly);
  }

  bool get isPrevious => !isUpcoming;

  String get status => isUpcoming
      ? WeeklyTeacherAssignmentService.statusUpcoming
      : WeeklyTeacherAssignmentService.statusPrevious;

  String get prettySection {
    final s = section.trim().toLowerCase();
    if (s == 'sub-junior' || s == 'sub junior') return 'Sub Junior';
    if (s == 'junior') return 'Junior';
    if (s == 'senior') return 'Senior';
    return section.isEmpty ? section : section[0].toUpperCase() + section.substring(1);
  }

  String get prettyDate => WeeklyTeacherAssignmentService.prettyDate(assignmentDate);

  String get shortDate => WeeklyTeacherAssignmentService.shortDate(assignmentDate);
}

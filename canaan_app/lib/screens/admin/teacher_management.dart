import 'package:flutter/material.dart';
import '../../services/language_service.dart';
import '../../widgets/admin_premium.dart';
import '../../widgets/animations.dart';
import 'add_teacher.dart';
import 'teacher_attendance.dart';
import 'teacher_details.dart';
import 'teacher_suspension.dart';
import 'teacher_tasks.dart';

class TeacherManagement extends StatelessWidget {
  const TeacherManagement({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar(tr('hub_teacher_mgmt')),
      body: LangBuilder(
        builder: (_) => SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionTitle(
              tr('hub_teacher_section'),
              accent: Canaan.royal,
            ),
            const SizedBox(height: 16),
            FadeInSlide(
              index: 0,
              child: _OptionCard(
                icon: Icons.person_add_rounded,
                title: tr('opt_add_teacher'),
                subtitle: tr('opt_add_teacher_sub'),
                gradient: const LinearGradient(
                    colors: [Color(0xFFFFA000), Color(0xFFFFB74D)]),
                onTap: () {
                  Navigator.push(
                      context, SlidePageRoute(page: const AddTeacher()));
                },
              ),
            ),
            const SizedBox(height: 12),
            FadeInSlide(
              index: 1,
              child: _OptionCard(
                icon: Icons.co_present_rounded,
                title: tr('opt_teacher_details'),
                subtitle: tr('opt_view_all_teachers'),
                gradient: const LinearGradient(
                    colors: [Color(0xFF1565C0), Color(0xFF42A5F5)]),
                onTap: () {
                  Navigator.push(
                      context,
                      SlidePageRoute(
                          page: const TeacherDetails()));
                },
              ),
            ),
            const SizedBox(height: 12),
            FadeInSlide(
              index: 2,
              child: _OptionCard(
                icon: Icons.fact_check_rounded,
                title: tr('opt_teacher_att'),
                subtitle: tr('opt_mark_teacher_att'),
                gradient: const LinearGradient(
                    colors: [Color(0xFF43A047), Color(0xFF66BB6A)]),
                onTap: () {
                  Navigator.push(
                      context,
                      SlidePageRoute(
                          page: const TeacherAttendanceAdmin()));
                },
              ),
            ),
            const SizedBox(height: 12),
            FadeInSlide(
              index: 3,
              child: _OptionCard(
                icon: Icons.no_accounts_rounded,
                title: tr('opt_teacher_susp'),
                subtitle: tr('opt_susp_teacher_sub'),
                gradient: const LinearGradient(
                    colors: [Color(0xFFD32F2F), Color(0xFFEF5350)]),
                onTap: () {
                  Navigator.push(
                      context,
                      SlidePageRoute(
                          page: const TeacherSuspension()));
                },
              ),
            ),
            const SizedBox(height: 12),
            FadeInSlide(
              index: 4,
              child: _OptionCard(
                icon: Icons.task_rounded,
                title: tr('nav_teacher_tasks'),
                subtitle: tr('task_assign_sub'),
                gradient: const LinearGradient(
                    colors: [Color(0xFF6D28D9), Color(0xFFA78BFA)]),
                onTap: () {
                  Navigator.push(
                      context,
                      SlidePageRoute(
                          page: const AdminTeacherTasksPage()));
                },
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Gradient gradient;
  final VoidCallback onTap;

  const _OptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.gradient,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      radius: 18,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Canaan.royal.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: Canaan.royal, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Canaan.semi(15.5, color: Canaan.ink),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Canaan.text(12.5, color: Canaan.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.arrow_forward_ios_rounded,
              color: Canaan.muted, size: 17),
        ],
      ),
    );
  }
}

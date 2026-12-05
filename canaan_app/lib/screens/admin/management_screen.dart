import 'package:flutter/material.dart';

import '../../services/language_service.dart';
import '../../widgets/admin_premium.dart';
import '../../widgets/animations.dart';
import 'alerts.dart';
import 'complaints.dart';
import 'download_center.dart';
import 'events_calendar.dart';
import 'lesson_plan.dart';
import 'notice_board.dart';
import 'school_gallery.dart';
import 'student_update.dart';
import 'update_link.dart';
import 'weekly_teacher_rotation.dart';

/// Admin Dashboard → Management.
///
/// Hub for admin management options. For now it hosts Lesson Plan.
class ManagementScreen extends StatelessWidget {
  final String adminName;
  const ManagementScreen({super.key, this.adminName = ''});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar(tr('nav_management')),
      body: LangBuilder(
        builder: (_) => SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdminHeader(
              icon: Icons.dashboard_rounded,
              title: tr('hub_mgmt_options'),
              subtitle: tr('hub_mgmt_sub'),
              accent: Canaan.royal,
            ),
            const SizedBox(height: 16),
            FadeInSlide(
              index: 0,
              child: _OptionCard(
                icon: Icons.menu_book_rounded,
                title: tr('nav_lesson_plan'),
                subtitle: tr('hub_make_lesson'),
                gradient: const LinearGradient(
                  colors: [Color(0xFF7B1FA2), Color(0xFFAB47BC)],
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    SlidePageRoute(
                        page: AdminLessonPlanPage(adminName: adminName)),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            FadeInSlide(
              index: 1,
              child: _OptionCard(
                icon: Icons.download_rounded,
                title: tr('nav_download'),
                subtitle: tr('hub_share_dl'),
                gradient: const LinearGradient(
                  colors: [Color(0xFF1565C0), Color(0xFF42A5F5)],
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    SlidePageRoute(
                        page: AdminDownloadCenterPage(adminName: adminName)),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            FadeInSlide(
              index: 2,
              child: _OptionCard(
                icon: Icons.campaign_rounded,
                title: tr('nav_notice_board'),
                subtitle: tr('hub_pub_notices'),
                gradient: const LinearGradient(
                  colors: [Color(0xFFB45309), Color(0xFFF59E0B)],
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    SlidePageRoute(
                          page: AdminNoticeBoardPage(adminName: adminName)),
                    );
                  },
                ),
              ),
            const SizedBox(height: 12),
            FadeInSlide(
              index: 3,
              child: _OptionCard(
                icon: Icons.event_rounded,
                title: tr('nav_events_calendar'),
                subtitle: tr('hub_events_sub'),
                gradient: const LinearGradient(
                  colors: [Color(0xFF1E3A8A), Color(0xFF3B82F6)],
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    SlidePageRoute(
                        page: AdminEventsCalendarPage(
                            adminName: adminName)),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            FadeInSlide(
              index: 4,
              child: _OptionCard(
                icon: Icons.photo_library_rounded,
                title: tr('nav_school_gallery'),
                subtitle: tr('hub_gallery_sub'),
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F766E), Color(0xFF14B8A6)],
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    SlidePageRoute(
                        page: AdminSchoolGalleryPage(
                            adminName: adminName)),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            FadeInSlide(
              index: 5,
              child: _OptionCard(
                icon: Icons.assignment_rounded,
                title: tr('nav_student_update'),
                subtitle: tr('hub_student_update_sub'),
                gradient: const LinearGradient(
                  colors: [Color(0xFF1E3A8A), Color(0xFF3B82F6)],
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    SlidePageRoute(
                        page: AdminStudentUpdatePage(
                            adminName: adminName)),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            FadeInSlide(
              index: 6,
              child: _OptionCard(
                icon: Icons.notification_important_rounded,
                title: tr('nav_alerts'),
                subtitle: tr('mgmt_alerts_sub'),
                gradient: const LinearGradient(
                  colors: [Color(0xFF7C2D12), Color(0xFFB45309)],
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    SlidePageRoute(
                        page: AdminAlertsPage(
                            adminName: adminName)),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            FadeInSlide(
              index: 7,
              child: _OptionCard(
                icon: Icons.report_problem_rounded,
                title: tr('nav_complaint'),
                subtitle: tr('mgmt_complaints_sub'),
                gradient: const LinearGradient(
                  colors: [Color(0xFFB91C1C), Color(0xFFEF4444)],
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    SlidePageRoute(
                        page: AdminComplaintsPage(
                            adminName: adminName)),
                    );
                  },
                ),
              ),
            const SizedBox(height: 12),
            FadeInSlide(
              index: 8,
              child: _OptionCard(
                icon: Icons.link_rounded,
                title: tr('nav_update_link'),
                subtitle: tr('mgmt_update_link_sub'),
                gradient: const LinearGradient(
                  colors: [Color(0xFF0B2A5B), Color(0xFF1565C0)],
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    SlidePageRoute(
                        page: AdminUpdateLinkPage(
                            adminName: adminName)),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            FadeInSlide(
              index: 9,
              child: _OptionCard(
                icon: Icons.event_repeat_rounded,
                title: tr('opt_weekly_rotation'),
                subtitle: tr('opt_weekly_rotation_sub'),
                gradient: const LinearGradient(
                  colors: [Color(0xFF7B1FA2), Color(0xFFAB47BC)],
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    SlidePageRoute(
                        page: WeeklyTeacherRotationPage(
                            adminName: adminName)),
                  );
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
          const Icon(
            Icons.arrow_forward_ios_rounded,
            color: Canaan.muted,
            size: 17,
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/credential_service.dart';
import '../../services/language_service.dart';
import '../../services/password_reset_service.dart';
import '../../widgets/admin_premium.dart';
import '../../widgets/animations.dart';
import 'credential_requests.dart';
import 'password_reset_requests.dart';

/// Admin Dashboard → Quick Links → Authentication.
///
/// Hub for account-security sections. Holds the Password Reset
/// Requests section — tapping it opens the full request list.
class AuthenticationPage extends StatefulWidget {
  final String adminName;
  const AuthenticationPage({super.key, this.adminName = ''});

  @override
  State<AuthenticationPage> createState() => _AuthenticationPageState();
}

class _AuthenticationPageState extends State<AuthenticationPage> {
  final _client = Supabase.instance.client;
  int _pendingCount = 0;
  int _pendingCredCount = 0;

  @override
  void initState() {
    super.initState();
    _loadPending();
  }

  Future<void> _loadPending() async {
    try {
      final rows = await _client
          .from(PasswordResetService.table)
          .select('id')
          .eq('status', PasswordResetService.statusPending);
      if (mounted) setState(() => _pendingCount = (rows as List).length);
    } catch (_) {}
    try {
      final rows = await _client
          .from(CredentialService.table)
          .select('id')
          .eq('status', CredentialService.statusPending);
      if (mounted) {
        setState(() => _pendingCredCount = (rows as List).length);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar(tr('nav_authentication')),
      body: LangBuilder(
        builder: (_) => RefreshIndicator(
        onRefresh: _loadPending,
        color: Canaan.royal,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AdminHeader(
                icon: Icons.lock_rounded,
                title: tr('hub_acct_sec'),
                subtitle: tr('hub_acct_sub'),
                accent: Canaan.royal,
              ),
              const SizedBox(height: 16),
              FadeInSlide(
                index: 0,
                child: _SectionCard(
                  icon: Icons.lock_reset_rounded,
                  title: tr('hub_pw_req'),
                  subtitle: _pendingCount > 0
                      ? trp('hub_waiting', {'n': '$_pendingCount'})
                      : tr('hub_review_recovery'),
                  badge: _pendingCount > 0 ? '$_pendingCount' : null,
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0B2A5B), Color(0xFF1565C0)],
                  ),
                  onTap: () {
                    Navigator.push(
                      context,
                      SlidePageRoute(
                          page: PasswordResetRequestsPage(
                              adminName: widget.adminName)),
                    ).then((_) => _loadPending());
                  },
                ),
              ),
              const SizedBox(height: 12),
              FadeInSlide(
                index: 1,
                child: _SectionCard(
                  icon: Icons.manage_accounts_rounded,
                  title: tr('hub_cred_req'),
                  subtitle: _pendingCredCount > 0
                      ? trp('hub_waiting', {'n': '$_pendingCredCount'})
                      : tr('hub_review_changes'),
                  badge:
                      _pendingCredCount > 0 ? '$_pendingCredCount' : null,
                  gradient: const LinearGradient(
                    colors: [Color(0xFF7B1FA2), Color(0xFFAB47BC)],
                  ),
                  onTap: () {
                    Navigator.push(
                      context,
                      SlidePageRoute(
                          page: CredentialRequestsPage(
                              adminName: widget.adminName)),
                    ).then((_) => _loadPending());
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? badge;
  final Gradient gradient;
  final VoidCallback onTap;

  const _SectionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.badge,
    required this.gradient,
    required this.onTap,
  });

  // Badge keeps the same pending-count content; only visuals change.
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
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Canaan.semi(15.5, color: Canaan.ink),
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(
                          color: Canaan.danger,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(badge!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Canaan.semi(11, color: Colors.white)),
                      ),
                    ],
                  ],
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

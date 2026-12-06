import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/providers/performance_provider.dart';
import '../auth/providers/auth_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final perfState = ref.watch(performanceProvider);

    final displayName = (authState.user?.name.trim().isNotEmpty ?? false)
        ? authState.user!.name
        : 'Local Guest';
    final displayEmail = (authState.user?.email.trim().isNotEmpty ?? false)
        ? authState.user!.email
        : 'Sign in to sync across devices';
    final initial = displayName.substring(0, 1).toUpperCase();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile & Preferences'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            const SizedBox(height: 12),
            CircleAvatar(
              radius: 40,
              backgroundColor: AppColors.primary,
              child: Text(
                initial,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              displayName,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              displayEmail,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 24),

            _buildSettingsGroup('Personal Performance', [
              _buildListTile(
                icon: Icons.track_changes_outlined,
                title: 'Track & Calendar History',
                subtitle:
                    '${perfState.todayScore.attendancePercentage.toInt()}% today attendance • ${perfState.todayScore.currentStreakDays}d streak',
                onTap: () => context.push('/track/calendar'),
              ),
              _buildListTile(
                icon: Icons.alarm_outlined,
                title: 'Focus Sessions',
                subtitle:
                    '${perfState.focusSessions.length} logged sessions • ${perfState.todayScore.formattedFocusTime} today',
                onTap: () {
                  ref.read(mainTabIndexProvider.notifier).setTab(2);
                  context.pop();
                },
              ),
            ]),
            const SizedBox(height: 16),

            _buildSettingsGroup('Account & Sync', [
              _buildListTile(
                icon: authState.isAuthenticated
                    ? Icons.cloud_done_outlined
                    : Icons.login_rounded,
                title: authState.isAuthenticated
                    ? 'Backend Sync (Connected)'
                    : 'Sign In / Create Account',
                subtitle: authState.isAuthenticated
                    ? 'Connected to ${ApiEndpoints.baseUrl}'
                    : 'Currently saving locally on this device',
                onTap: () {
                  if (!authState.isAuthenticated) {
                    context.push('/auth');
                  }
                },
              ),
              if (authState.isAuthenticated)
                _buildListTile(
                  icon: Icons.logout_rounded,
                  title: 'Sign Out',
                  subtitle: 'Clear session token from this device',
                  onTap: () async {
                    await ref.read(authProvider.notifier).logout();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Signed out')),
                    );
                  },
                ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsGroup(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            title,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _buildListTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: AppColors.primary),
      title: Text(
        title,
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(
          color: AppColors.textMuted,
          fontSize: 12,
        ),
      ),
      trailing:
          const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
      onTap: onTap,
    );
  }
}

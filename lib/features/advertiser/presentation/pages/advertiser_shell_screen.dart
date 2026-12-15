import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/brand_app_bar.dart';
import '../../../../core/api/api_client.dart';
import '../../../auth/data/models/auth_models.dart';
import 'advertiser_dashboard_screen.dart';

/// Single-page shell for the Advertiser (company owner) role - there's only
/// one thing for them to see on mobile (their own campaign dashboard), so
/// unlike MentorShellScreen/AdminShellScreen there's no bottom nav here.
/// Renewing, uploading and editing creative stay Admin/Web-only.
class AdvertiserShellScreen extends StatefulWidget {
  const AdvertiserShellScreen(
      {super.key,
      required this.apiClient,
      required this.session,
      required this.onSignOut});
  final ApiClient apiClient;
  final AuthSession session;
  final Future<void> Function() onSignOut;

  @override
  State<AdvertiserShellScreen> createState() => _AdvertiserShellScreenState();
}

class _AdvertiserShellScreenState extends State<AdvertiserShellScreen> {
  final _dashboardKey = GlobalKey<AdvertiserDashboardScreenState>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: BrandAppBar(
        title: 'Dashboard',
        icon: Icons.campaign_outlined,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: () => _dashboardKey.currentState?.refresh(),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sign out',
            onPressed: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: const Text('Sign out'),
                  content: const Text('Are you sure you want to sign out?'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        child: const Text('Sign out')),
                  ],
                ),
              );
              if (confirmed == true) await widget.onSignOut();
            },
          ),
        ],
      ),
      body: AdvertiserDashboardScreen(
          key: _dashboardKey, apiClient: widget.apiClient),
    );
  }
}

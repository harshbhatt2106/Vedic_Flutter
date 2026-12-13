import 'package:flutter/material.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../../auth/data/models/auth_models.dart';
import '../dashboard/mentor_dashboard_screen.dart';
import '../my_members/mentor_my_members_screen.dart';
import '../shared_profiles/mentor_shared_profiles_screen.dart';
import '../request_members/mentor_request_members_screen.dart';

/// Mirrors Controls/MentorBottomNavigation.xaml(.cs): exactly 4 bottom-nav
/// destinations — Home (Dashboard), Members (MyMembersPage), Shared
/// (SharedProfilesPage), Requests (RequestAdminPage). A mentor is never
/// meant to browse every VedicVivah member's profile - the only way a
/// member reaches a mentor's list is by being assigned (by admin) or by
/// being requested here and approved; member profile/chat detail views are
/// pushed as detail routes from My Members, so they aren't tabs here either.
class MentorShellScreen extends StatefulWidget {
  const MentorShellScreen({super.key, required this.apiClient, required this.session, required this.onSignOut});
  final ApiClient apiClient;
  final AuthSession session;
  final Future<void> Function() onSignOut;

  @override
  State<MentorShellScreen> createState() => _MentorShellScreenState();
}

class _MentorShellScreenState extends State<MentorShellScreen> {
  int _index = 0;

  void _navigateFromDashboard(int navIndex) => setState(() => _index = navIndex);

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      MentorDashboardScreen(apiClient: widget.apiClient, onNavigate: _navigateFromDashboard),
      MentorMyMembersScreen(apiClient: widget.apiClient),
      MentorSharedProfilesScreen(apiClient: widget.apiClient),
      MentorRequestMembersScreen(apiClient: widget.apiClient),
    ];

    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: AppBar(
        backgroundColor: AppPalette.surface,
        foregroundColor: AppPalette.darkMaroon,
        title: const Text('VedicVivah', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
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
                    TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
                    FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Sign out')),
                  ],
                ),
              );
              if (confirmed == true) await widget.onSignOut();
            },
          ),
        ],
      ),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        backgroundColor: AppPalette.surface,
        indicatorColor: AppPalette.champagne,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Members'),
          NavigationDestination(icon: Icon(Icons.share_outlined), selectedIcon: Icon(Icons.share), label: 'Shared'),
          NavigationDestination(icon: Icon(Icons.inbox_outlined), selectedIcon: Icon(Icons.inbox), label: 'Requests'),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../../auth/data/models/auth_models.dart';
import '../dashboard/mentor_dashboard_screen.dart';

/// Mirrors Controls/MentorBottomNavigation.xaml(.cs): exactly 4 bottom-nav
/// destinations — Home (Dashboard), Members (MyMembersPage), Shared
/// (SharedProfilesPage), Requests (RequestAdminPage). BrowseProfilesPage
/// and MentorMemberChatsPage/MentorProfileViewPage are not on the bottom
/// bar in MAUI either — they're pushed as detail routes, so they aren't
/// tabs here.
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

  void _navigateFromDashboard(int? navIndex, {bool openBrowseProfiles = false}) {
    if (openBrowseProfiles) {
      // TODO: push MentorBrowseProfilesScreen once implemented.
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Browse Profiles is not implemented yet.')));
      return;
    }
    if (navIndex != null) setState(() => _index = navIndex);
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      MentorDashboardScreen(apiClient: widget.apiClient, onNavigate: _navigateFromDashboard),
      const _MentorModuleNotImplemented(title: 'My Members'),
      const _MentorModuleNotImplemented(title: 'Shared Profiles'),
      const _MentorModuleNotImplemented(title: 'Mentor Requests'),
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

class _MentorModuleNotImplemented extends StatelessWidget {
  const _MentorModuleNotImplemented({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.construction_outlined, size: 42, color: AppPalette.gold),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.headlineMedium, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            const Text(
              'This Mentor module is recorded in the implementation plan and has not been built yet.',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'sans-serif', color: AppPalette.secondary, height: 1.5),
            ),
          ]),
        ),
      );
}

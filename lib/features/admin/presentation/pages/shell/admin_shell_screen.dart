import 'package:flutter/material.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../app/theme/app_icons.dart';
import '../../../../../app/theme/brand_mark.dart';
import '../../../../../core/api/api_client.dart';
import '../../../../auth/data/models/auth_models.dart';
import '../dashboard/admin_dashboard_screen.dart';
import '../pending_requests/pending_requests_screen.dart';
import '../members/admin_members_screen.dart';
import '../activities/admin_activity_log_screen.dart';
import '../reports/admin_reports_screen.dart';
import '../mentors/admin_mentor_management_screen.dart';
import '../mentor_requests/admin_mentor_requests_screen.dart';
import '../support/admin_support_screen.dart';
import '../privacy_policy/admin_privacy_policy_screen.dart';
import '../subscription_plans/admin_subscription_plans_screen.dart';
import '../payment_history/admin_payment_history_screen.dart';
import '../success_stories/admin_success_stories_screen.dart';
import '../settings/admin_settings_screen.dart';
import '../account_settings/admin_profile_screen.dart';
import '../master_data/admin_master_data_screen.dart';

class AdminShellScreen extends StatefulWidget {
  const AdminShellScreen({
    super.key,
    required this.apiClient,
    required this.session,
    required this.onSignOut,
  });

  final ApiClient apiClient;
  final AuthSession session;
  final Future<void> Function() onSignOut;

  @override
  State<AdminShellScreen> createState() => _AdminShellScreenState();
}

class _AdminShellScreenState extends State<AdminShellScreen> {
  String _selected = 'Dashboard';

  static const _modules = <_AdminModule>[
    _AdminModule('Dashboard', AppIcons.dashboard, AppIcons.dashboardFill),
    _AdminModule('Profile Reviews', AppIcons.profileReviews, AppIcons.profileReviewsFill),
    _AdminModule('Members', AppIcons.members, AppIcons.membersFill),
    _AdminModule('Reports', AppIcons.reports, AppIcons.reportsFill),
    _AdminModule('Activity Log', AppIcons.activityLog, AppIcons.activityLogFill),
    _AdminModule('Mentors', AppIcons.mentors, AppIcons.mentorsFill),
    _AdminModule('Mentor Requests', AppIcons.mentorRequests, AppIcons.mentorRequestsFill),
    _AdminModule('Master Data', AppIcons.masterData, AppIcons.masterDataFill),
    _AdminModule('Subscription Plans', AppIcons.subscriptionPlans, AppIcons.subscriptionPlansFill),
    _AdminModule('Payment History', AppIcons.paymentHistory, AppIcons.paymentHistoryFill),
    _AdminModule('Privacy Policy', AppIcons.privacyPolicy, AppIcons.privacyPolicyFill),
    _AdminModule('Success Stories', AppIcons.successStories, AppIcons.successStoriesFill),
    _AdminModule('Support', AppIcons.support, AppIcons.supportFill),
    _AdminModule('Settings', AppIcons.settings, AppIcons.settingsFill),
    _AdminModule('My Profile', AppIcons.myProfile, AppIcons.myProfileFill),
  ];

  void _select(String value) => setState(() => _selected = value);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppPalette.surface,
        foregroundColor: AppPalette.darkMaroon,
        elevation: 0,
        titleSpacing: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('VEDICVIVAH', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, letterSpacing: 2, color: AppPalette.gold, fontWeight: FontWeight.w700)),
          Text(_selected, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppPalette.ink)),
        ]),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: CircleAvatar(
              radius: 17,
              backgroundColor: AppPalette.champagne,
              foregroundColor: AppPalette.maroon,
              child: Text(widget.session.userName.isEmpty ? 'A' : widget.session.userName.substring(0, 1).toUpperCase()),
            ),
          ),
        ],
      ),
      drawer: Drawer(
        backgroundColor: AppPalette.surface,
        child: SafeArea(
          child: Column(children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppPalette.darkMaroon, AppPalette.maroon]),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const BrandMark(size: 52, glow: true),
                const SizedBox(height: 12),
                const Text('VedicVivah', style: TextStyle(fontSize: 24, color: AppPalette.surface, fontWeight: FontWeight.w700)),
                const Text('ADMIN CONSOLE', style: TextStyle(fontFamily: 'sans-serif', color: AppPalette.champagne, letterSpacing: 2, fontSize: 10)),
                const SizedBox(height: 14),
                Text(widget.session.userName, style: const TextStyle(color: AppPalette.surface, fontWeight: FontWeight.w600)),
              ]),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 10),
                children: [
                  for (final module in _modules)
                    _DrawerTile(
                      label: module.label,
                      icon: module.icon,
                      iconFill: module.iconFill,
                      selected: _selected == module.label,
                      onTap: () {
                        Navigator.of(context).pop();
                        _select(module.label);
                      },
                    ),
                ],
              ),
            ),
            const Divider(color: AppPalette.border, height: 1),
            ListTile(
              leading: Container(
                width: 34, height: 34,
                decoration: BoxDecoration(shape: BoxShape.circle, color: AppPalette.error.withValues(alpha: .1)),
                child: const Icon(AppIcons.signOut, color: AppPalette.error, size: 18),
              ),
              title: const Text('Sign out', style: TextStyle(fontFamily: 'sans-serif', color: AppPalette.error, fontWeight: FontWeight.w600)),
              onTap: () async {
                Navigator.of(context).pop();
                await widget.onSignOut();
              },
            ),
          ]),
        ),
      ),
      body: switch (_selected) {
        'Dashboard' => AdminDashboardScreen(
            key: const ValueKey('admin-dashboard'),
            apiClient: widget.apiClient,
            userName: widget.session.userName,
            onOpenModule: _select,
          ),
        'Profile Reviews' => PendingRequestsScreen(
            key: const ValueKey('admin-profile-reviews'),
            apiClient: widget.apiClient,
          ),
        'Members' => AdminMembersScreen(
            key: const ValueKey('admin-members'),
            apiClient: widget.apiClient,
          ),
        'Activity Log' => AdminActivityLogScreen(
            key: const ValueKey('admin-activity-log'),
            apiClient: widget.apiClient,
          ),
        'Reports' => AdminReportsScreen(
            key: const ValueKey('admin-reports'),
            apiClient: widget.apiClient,
          ),
        'Mentors' => AdminMentorManagementScreen(
            key: const ValueKey('admin-mentors'),
            apiClient: widget.apiClient,
          ),
        'Mentor Requests' => AdminMentorRequestsScreen(
            key: const ValueKey('admin-mentor-requests'),
            apiClient: widget.apiClient,
          ),
        'Support' => AdminSupportScreen(
            key: const ValueKey('admin-support'),
            apiClient: widget.apiClient,
          ),
        'Privacy Policy' => AdminPrivacyPolicyScreen(
            key: const ValueKey('admin-privacy-policy'),
            apiClient: widget.apiClient,
          ),
        'Subscription Plans' => AdminSubscriptionPlansScreen(
            key: const ValueKey('admin-subscription-plans'),
            apiClient: widget.apiClient,
          ),
        'Payment History' => AdminPaymentHistoryScreen(
            key: const ValueKey('admin-payment-history'),
            apiClient: widget.apiClient,
          ),
        'Success Stories' => AdminSuccessStoriesScreen(
            key: const ValueKey('admin-success-stories'),
            apiClient: widget.apiClient,
          ),
        'Settings' => AdminSettingsScreen(
            key: const ValueKey('admin-settings'),
            apiClient: widget.apiClient,
          ),
        'My Profile' => AdminProfileScreen(
            key: const ValueKey('admin-profile'),
            apiClient: widget.apiClient,
          ),
        'Master Data' => AdminMasterDataScreen(
            key: const ValueKey('admin-master-data'),
            apiClient: widget.apiClient,
          ),
        _ => _ModuleNotImplementedScreen(module: _selected),
      },
    );
  }
}

class _AdminModule {
  const _AdminModule(this.label, this.icon, this.iconFill);
  final String label;
  final IconData icon;
  final IconData iconFill;
}

class _DrawerTile extends StatelessWidget {
  const _DrawerTile({required this.label, required this.icon, required this.iconFill, required this.selected, required this.onTap});
  final String label;
  final IconData icon, iconFill;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 180),
    curve: Curves.easeOut,
    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: selected ? AppPalette.champagne.withValues(alpha: .45) : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
    ),
    child: ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      leading: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 34, height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: selected
              ? const LinearGradient(colors: [AppPalette.gold, AppPalette.maroon])
              : LinearGradient(colors: [AppPalette.secondary.withValues(alpha: .12), AppPalette.secondary.withValues(alpha: .12)]),
        ),
        child: Icon(selected ? iconFill : icon, size: 17, color: selected ? AppPalette.champagne : AppPalette.secondary),
      ),
      title: Text(label, style: TextStyle(fontFamily: 'sans-serif', fontSize: 13, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: AppPalette.ink)),
      onTap: onTap,
    ),
  );
}

class _ModuleNotImplementedScreen extends StatelessWidget {
  const _ModuleNotImplementedScreen({required this.module});
  final String module;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(AppIcons.underConstruction, size: 42, color: AppPalette.gold),
            const SizedBox(height: 16),
            Text(module, style: Theme.of(context).textTheme.headlineMedium, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            const Text(
              'This Admin module is recorded in the implementation audit and has not been built yet. No sample data or fake actions are shown.',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'sans-serif', color: AppPalette.secondary, height: 1.5),
            ),
          ]),
        ),
      );
}

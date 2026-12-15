import 'package:flutter/material.dart';
import '../../../../../core/widgets/brand_app_bar.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../app/theme/app_icons.dart';
import '../../../../../core/api/api_client.dart';
import '../../../../../core/notifications/push_notification_router.dart';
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
import '../advertisements/admin_advertisements_screen.dart';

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
    _AdminModule('Dashboard', AppIcons.dashboard, AppIcons.dashboardFill, AppPalette.maroon),
    _AdminModule('Profile Reviews', AppIcons.profileReviews, AppIcons.profileReviewsFill, const Color(0xFF5276A5)),
    _AdminModule('Members', AppIcons.members, AppIcons.membersFill, const Color(0xFF547A78)),
    _AdminModule('Reports', AppIcons.reports, AppIcons.reportsFill, const Color(0xFFBF6A02)),
    _AdminModule('Activity Log', AppIcons.activityLog, AppIcons.activityLogFill, const Color(0xFF477F91)),
    _AdminModule('Mentors', AppIcons.mentors, AppIcons.mentorsFill, const Color(0xFF8B6A9A)),
    _AdminModule('Mentor Requests', AppIcons.mentorRequests, AppIcons.mentorRequestsFill, const Color(0xFFAD5B79)),
    _AdminModule('Master Data', AppIcons.masterData, AppIcons.masterDataFill, const Color(0xFF547A78)),
    _AdminModule('Subscription Plans', AppIcons.subscriptionPlans, AppIcons.subscriptionPlansFill, AppPalette.gold),
    _AdminModule('Payment History', AppIcons.paymentHistory, AppIcons.paymentHistoryFill, const Color(0xFF5276A5)),
    _AdminModule('Advertisements', AppIcons.advertisements, AppIcons.advertisementsFill, const Color(0xFFBF6A02)),
    _AdminModule('Privacy Policy', AppIcons.privacyPolicy, AppIcons.privacyPolicyFill, const Color(0xFF547A78)),
    _AdminModule('Success Stories', AppIcons.successStories, AppIcons.successStoriesFill, const Color(0xFF9B5368)),
    _AdminModule('Support', AppIcons.support, AppIcons.supportFill, const Color(0xFF477F91)),
    _AdminModule('Settings', AppIcons.settings, AppIcons.settingsFill, AppPalette.gold),
    _AdminModule('My Profile', AppIcons.myProfile, AppIcons.myProfileFill, AppPalette.gold),
  ];

  void _select(String value) => setState(() => _selected = value);

  @override
  void initState() {
    super.initState();
    PushNotificationRouter.pending.addListener(_handlePendingNotificationTap);
    WidgetsBinding.instance.addPostFrameCallback((_) => _handlePendingNotificationTap());
  }

  @override
  void dispose() {
    PushNotificationRouter.pending.removeListener(_handlePendingNotificationTap);
    super.dispose();
  }

  // Mirrors user_panel_shell.dart's _handlePendingNotificationTap - an Admin
  // tapping a push (ProfilePendingReview) needs routing here too, since this
  // shell is a separate widget tree from the User one.
  void _handlePendingNotificationTap() {
    final tap = PushNotificationRouter.pending.value;
    if (tap == null || !mounted) return;
    PushNotificationRouter.pending.value = null;
    final notificationId = tap.notificationId;
    if (notificationId != null && notificationId.isNotEmpty) {
      widget.apiClient.put('/notifications/$notificationId/read', body: {}, authenticated: true).then((_) {}).catchError((_) {});
    }
    final target = switch (tap.type?.toLowerCase()) {
      'profilependingreview' => 'Profile Reviews',
      _ => 'Dashboard',
    };
    setState(() => _selected = target);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: BrandAppBar(
        title: _selected == 'Dashboard' ? 'Admin Dashboard' : _selected,
        titleSpacing: 16,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: CircleAvatar(
              radius: 17,
              backgroundColor: AppPalette.champagne,
              foregroundColor: AppPalette.darkMaroon,
              child: Text(
                widget.session.userName.trim().isEmpty
                    ? 'A'
                    : widget.session.userName.trim()[0].toUpperCase(),
              ),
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
                      color: module.color,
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
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppPalette.error.withValues(alpha: .13),
                ),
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
        'Advertisements' => AdminAdvertisementsScreen(
            key: const ValueKey('admin-advertisements'),
            apiClient: widget.apiClient,
          ),
        _ => _ModuleNotImplementedScreen(module: _selected),
      },
    );
  }
}

class _AdminModule {
  const _AdminModule(this.label, this.icon, this.iconFill, this.color);
  final String label;
  final IconData icon;
  final IconData iconFill;
  final Color color;
}

class _DrawerTile extends StatelessWidget {
  const _DrawerTile({required this.label, required this.icon, required this.iconFill, required this.color, required this.selected, required this.onTap});
  final String label;
  final IconData icon, iconFill;
  final Color color;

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
      leading: Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: selected ? .22 : .13),
        ),
        child: Icon(
          selected ? iconFill : icon,
          size: 18,
          color: color,
        ),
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

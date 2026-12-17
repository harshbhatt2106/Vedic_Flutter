import 'package:flutter/material.dart';
import '../../../../core/widgets/brand_app_bar.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/app_icons.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/storage/session_store.dart';
import '../../../auth/data/models/auth_models.dart';
import '../../../../core/notifications/push_notification_router.dart';
import '../../../admin/presentation/widgets/admin_motion.dart';
import 'dashboard/user_dashboard_screen.dart';
import 'user_tools_screen.dart';
import 'user_interests_screen.dart';
import 'user_workspace_screen.dart';
import 'user_account_privacy_screen.dart';
import '../../../../core/errors/friendly_error_message.dart';

class UserPanelShell extends StatefulWidget {
  const UserPanelShell({super.key, required this.apiClient, required this.session, required this.onSignOut});
  final ApiClient apiClient;
  final AuthSession session;
  final Future<void> Function() onSignOut;

  @override
  State<UserPanelShell> createState() => _UserPanelShellState();
}

class _UserPanelShellState extends State<UserPanelShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final GlobalKey<UserDashboardScreenState> _dashboardKey = GlobalKey<UserDashboardScreenState>();
  int _index = 0;
  int _workspaceInitialTab = 0;
  String? _biodataSection;

  // The shell uses IndexedStack instead of pushing every main destination
  // onto Navigator. Keep an explicit history so Back restores the exact
  // previous destination, including the selected workspace tab.
  final List<(int, int, String?)> _navigationHistory = [];

  void _rememberCurrentLocation() {
    final current = (_index, _workspaceInitialTab, _biodataSection);
    if (_navigationHistory.isNotEmpty && _navigationHistory.last == current) {
      return;
    }
    _navigationHistory.add(current);
    if (_navigationHistory.length > 50) {
      _navigationHistory.removeAt(0);
    }
  }

  void _handleBackNavigation() {
    if (_navigationHistory.isNotEmpty) {
      final previous = _navigationHistory.removeLast();
      setState(() {
        _index = previous.$1;
        _workspaceInitialTab = previous.$2;
        _biodataSection = previous.$3;
      });
      if (_index == 0) _dashboardKey.currentState?.refresh();
      return;
    }

    // With no recorded destination, retain the existing Dashboard fallback.
    if (_index != 0) {
      setState(() {
        _index = 0;
        _workspaceInitialTab = 0;
        _biodataSection = null;
      });
      _dashboardKey.currentState?.refresh();
    }
  }
  // The dashboard's "what's missing" chips route here instead of through
  // _navigateFromDashboard(11), so the biodata editor opens straight to the
  // relevant card rather than wherever it was last left.
  Future<void> _openBiodataSection(String sectionId) async {
    if (_approvalRestricted || _subscriptionExpired) await _loadAccountAccess();
    if (!mounted) return;
    if (_index != 6 || _workspaceInitialTab != 1 || _biodataSection != sectionId) {
      _rememberCurrentLocation();
    }
    setState(() {
      _biodataSection = sectionId;
      _workspaceInitialTab = 1;
      _index = 6;
    });
  }
  Future<void> _navigateFromDashboard(int target) async {
    // Approval or subscription status may have changed while this session was
    // open. Refresh before enforcing the restriction so a since-approved or
    // since-renewed member is not left locked (or shown the wrong reason).
    if (_approvalRestricted || _subscriptionExpired) await _loadAccountAccess();
    if (!mounted) return;
    // target >= 10 maps to workspace tab (target - 10); 15 is the Subscription tab.
    if (_subscriptionExpired && target != 15) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This section unlocks once you renew your plan.'),
        ),
      );
      return;
    }
    if (_approvalRestricted && target != 0 && target != 7 && target != 11 && target != 15) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This section unlocks once admin approves your profile.'),
        ),
      );
      return;
    }
    final nextIndex = target >= 10 ? 6 : target;
    final nextWorkspaceTab = target >= 10 ? target - 10 : _workspaceInitialTab;
    if (_index != nextIndex ||
        (nextIndex == 6 && _workspaceInitialTab != nextWorkspaceTab)) {
      _rememberCurrentLocation();
    }
    setState(() {
      if (target >= 10) {
        _workspaceInitialTab = target - 10;
        _index = 6;
      } else {
        _index = target;
      }
    });
    if (_index == 0) _dashboardKey.currentState?.refresh();
  }
  // Mirrors MAUI's FirebaseNotificationService.NavigateForType: routes a
  // tapped push notification to the matching screen inside this shell.
  void _handlePendingNotificationTap(){
    final tap=PushNotificationRouter.pending.value;
    if(tap==null||!mounted)return;
    PushNotificationRouter.pending.value=null;
    final notificationId=tap.notificationId;
    if(notificationId!=null&&notificationId.isNotEmpty){
      // Best-effort: a tapped push notification was already read on the
      // device, so mark it read server-side too, same as tapping it inside
      // the in-app Notifications list does.
      widget.apiClient.put('/notifications/$notificationId/read',body:{},authenticated:true).then((_){}).catchError((_){});
    }
    final target=switch(tap.type?.toLowerCase()){
      'newmessage'=>13,
      'profileapproved'||'profilerejected'=>11,
      _=>1,
    };
    _navigateFromDashboard(target);
  }
  void _openSidebar() {
    _scaffoldKey.currentState?.openDrawer();
  }
  Future<void> _selectPanel(int index, {int? workspaceTab}) async {
    final wasRestricted = _approvalRestricted || _subscriptionExpired;

    // A profile can be approved, or a plan renewed, by the time the next tap
    // lands. Re-check before rejecting a navigation tap based on stale state.
    if (wasRestricted) await _loadAccountAccess();
    if (!mounted) return;

    // Once the plan/free trial has expired, every other section is locked -
    // only the Subscription workspace tab (index 6, tab 5) stays reachable,
    // matching Web's ALLOWED_WHEN_EXPIRED = ['/plans'].
    final allowed = _subscriptionExpired
        ? const {6}
        : _approvalRestricted
            ? const {0, 1, 6, 7}
            : const {0, 1, 2, 3, 4, 5, 6, 7};
    // While the profile is pending/rejected, only the Biodata (tab 1),
    // Support (tab 4) and Subscription (tab 5, so an expired plan can still
    // be renewed) workspace tabs stay open - matches Web's
    // ALLOWED_WHEN_PENDING = ['/dashboard', '/profile', '/notifications', '/support', '/plans'].
    final blockedWorkspaceTab = (_approvalRestricted && index == 6 && workspaceTab != 1 && workspaceTab != 4 && workspaceTab != 5) ||
        (_subscriptionExpired && index == 6 && workspaceTab != 5);

    Navigator.of(context).pop();
    if (!allowed.contains(index) || blockedWorkspaceTab) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _subscriptionExpired
                ? 'This section unlocks once you renew your plan.'
                : 'This section unlocks once admin approves your profile.',
          ),
        ),
      );
      return;
    }

    final nextWorkspaceTab = index == 6 ? (workspaceTab ?? 0) : _workspaceInitialTab;
    if (_index != index ||
        (index == 6 && _workspaceInitialTab != nextWorkspaceTab)) {
      _rememberCurrentLocation();
    }
    setState(() {
      _index = index;
      if (index == 6) _workspaceInitialTab = workspaceTab ?? 0;
    });
    if (index == 0) _dashboardKey.currentState?.refresh();

    // Preserve the existing account/subscription refresh when entering these
    // areas, without issuing the same request twice after the refresh above.
    if ((index == 6 || index == 7) && !wasRestricted) {
      _loadAccountAccess();
    }
  }
  Widget _drawerItem({
    required IconData icon,
    required String title,
    required bool selected,
    bool enabled = true,
    required VoidCallback onTap,
    Color color = AppPalette.maroon,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 1),
    child: ListTile(
      leading: Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: !enabled
              ? AppPalette.secondary.withValues(alpha: .08)
              : color.withValues(alpha: selected ? .22 : .13),
        ),
        child: Icon(
          icon,
          size: 18,
          color: !enabled
              ? AppPalette.secondary.withValues(alpha: .38)
              : color,
        ),
      ),
      title: Text(title, style: TextStyle(
        color: !enabled ? AppPalette.secondary.withValues(alpha: .55) : selected ? AppPalette.darkMaroon : AppPalette.ink,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        fontSize: 14,
      )),
      trailing: enabled ? null : const Icon(Icons.lock_outline_rounded, size: 16, color: AppPalette.secondary),
      selected: selected,
      selectedColor: AppPalette.maroon,
      selectedTileColor: AppPalette.champagne.withValues(alpha: .4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14),
      visualDensity: const VisualDensity(vertical: -1),
      minVerticalPadding: 9,
      onTap: enabled
          ? onTap
          : () {
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    _subscriptionExpired
                        ? 'This section unlocks once you renew your plan.'
                        : 'This section unlocks once admin approves your profile.',
                  ),
                ),
              );
            },
    ),
  );
  Widget _sectionLabel(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 18, 12, 7),
    child: Text(text, style: const TextStyle(
      color: AppPalette.secondary, fontSize: 10,
      fontWeight: FontWeight.w700, letterSpacing: 1.3,
    )),
  );
  Widget _buildSidebar() => Drawer(
    backgroundColor: AppPalette.background,
    child: SafeArea(child: Column(children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        decoration: const BoxDecoration(color: AppPalette.darkMaroon),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('YOUR PERSONAL SPACE', style: TextStyle(
            color: AppPalette.champagne, fontSize: 10,
            letterSpacing: 1.5, fontWeight: FontWeight.w600,
          )),
          const SizedBox(height: 12),
          Material(
            color: Colors.white.withValues(alpha: .07),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _selectPanel(6, workspaceTab: 1),
              child: Padding(
                padding: const EdgeInsets.all(11),
                child: Row(children: [
                  Container(
                    width: 46, height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppPalette.gold.withValues(alpha: .18),
                      border: Border.all(color: AppPalette.gold.withValues(alpha: .75), width: 1.3),
                    ),
                    child: Text(
                      _sidebarDisplayName.isNotEmpty ? _sidebarDisplayName[0].toUpperCase() : 'V',
                      style: const TextStyle(color: AppPalette.champagne, fontWeight: FontWeight.w700, fontSize: 18),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_sidebarDisplayName, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
                      const SizedBox(height: 3),
                      const Text('View your profile', style: TextStyle(color: AppPalette.champagne, fontSize: 11)),
                    ],
                  )),
                  const Icon(Icons.chevron_right_rounded, color: AppPalette.gold, size: 21),
                ]),
              ),
            ),
          ),
        ]),
      ),
      Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(10, 12, 10, 16), children: [
        _drawerItem(icon: Icons.home_outlined, title: 'Dashboard', selected: _index == 0, enabled: !_subscriptionExpired, onTap: () => _selectPanel(0), color: AppPalette.maroon),
        _drawerItem(icon: Icons.notifications_none_rounded, title: 'Notifications', selected: _index == 1, enabled: !_subscriptionExpired, onTap: () => _selectPanel(1), color: AppPalette.gold),
        _drawerItem(icon: Icons.favorite_border_rounded, title: 'Shortlisted Profiles', selected: _index == 2, enabled: !_approvalRestricted && !_subscriptionExpired, onTap: () => _selectPanel(2), color: const Color(0xFF9B5368)),
        _drawerItem(icon: Icons.block_outlined, title: 'Blocked Users', selected: _index == 3, enabled: !_approvalRestricted && !_subscriptionExpired, onTap: () => _selectPanel(3), color: AppPalette.error),
        _drawerItem(icon: Icons.flag_outlined, title: 'My Reports', selected: _index == 4, enabled: !_approvalRestricted && !_subscriptionExpired, onTap: () => _selectPanel(4), color: const Color(0xFFBF6A02)),
        _drawerItem(icon: Icons.favorite_outline_rounded, title: 'Interests', selected: _index == 5, enabled: !_approvalRestricted && !_subscriptionExpired, onTap: () => _selectPanel(5), color: const Color(0xFFAD5B79)),
        _sectionLabel('MY WORKSPACE'),
        _drawerItem(icon: Icons.search_rounded, title: 'Find Matches', selected: _index == 6 && _workspaceInitialTab == 0, enabled: !_approvalRestricted && !_subscriptionExpired, onTap: () => _selectPanel(6, workspaceTab: 0), color: const Color(0xFF5276A5)),
        _drawerItem(icon: Icons.person_outline_rounded, title: 'My Profile / Biodata', selected: _index == 6 && _workspaceInitialTab == 1, enabled: !_subscriptionExpired, onTap: () => _selectPanel(6, workspaceTab: 1), color: AppPalette.gold),
        _drawerItem(icon: Icons.photo_library_outlined, title: 'Photos', selected: _index == 6 && _workspaceInitialTab == 2, enabled: !_approvalRestricted && !_subscriptionExpired, onTap: () => _selectPanel(6, workspaceTab: 2), color: const Color(0xFF547A78)),
        _drawerItem(icon: Icons.chat_bubble_outline_rounded, title: 'Chat / Messages', selected: _index == 6 && _workspaceInitialTab == 3, enabled: !_approvalRestricted && !_subscriptionExpired, onTap: () => _selectPanel(6, workspaceTab: 3), color: const Color(0xFF477F91)),
        _drawerItem(icon: Icons.support_agent_outlined, title: 'Support', selected: _index == 6 && _workspaceInitialTab == 4, enabled: !_subscriptionExpired, onTap: () => _selectPanel(6, workspaceTab: 4), color: const Color(0xFF477F91)),
        _drawerItem(icon: Icons.workspace_premium_outlined, title: 'Subscription', selected: _index == 6 && _workspaceInitialTab == 5, onTap: () => _selectPanel(6, workspaceTab: 5), color: AppPalette.gold),
        _drawerItem(icon: Icons.contacts_outlined, title: 'Reference Contacts', selected: _index == 6 && _workspaceInitialTab == 6, enabled: !_approvalRestricted && !_subscriptionExpired, onTap: () => _selectPanel(6, workspaceTab: 6), color: const Color(0xFF8B6A9A)),
        _drawerItem(icon: Icons.support_agent_rounded, title: 'Mentor', selected: _index == 6 && _workspaceInitialTab == 7, enabled: !_approvalRestricted && !_subscriptionExpired, onTap: () => _selectPanel(6, workspaceTab: 7), color: const Color(0xFF8B6A9A)),
        const Divider(height: 24, color: AppPalette.border),
        _drawerItem(icon: Icons.privacy_tip_outlined, title: 'Account & Privacy', selected: _index == 7, enabled: !_subscriptionExpired, onTap: () => _selectPanel(7), color: const Color(0xFF547A78)),
        const Divider(height: 24, color: AppPalette.border),
        _drawerItem(icon: AppIcons.signOut, title: 'Sign out', selected: false, onTap: () { Navigator.of(context).pop(); widget.onSignOut(); }, color: AppPalette.error),
      ])),
    ])),
  );
  bool _policyLoading = true;
  String? _policyError;
  bool _subscriptionExpired = false;
  bool _approvalRestricted = false;
  Map<String,dynamic> _sidebarProfile = {};
  List<Map<String,dynamic>> _pendingPolicies = [];
  @override void initState(){super.initState();_checkPendingPolicies();PushNotificationRouter.pending.addListener(_handlePendingNotificationTap);WidgetsBinding.instance.addPostFrameCallback((_)=>_handlePendingNotificationTap());}
  @override void dispose(){PushNotificationRouter.pending.removeListener(_handlePendingNotificationTap);super.dispose();}
  Future<void> _checkPendingPolicies() async {
    if(mounted)setState(() { _policyLoading=true; _policyError=null; });
    try {
      final r=await widget.apiClient.get('/privacy-policy/pending-acceptance',authenticated:true);
      if(r['success']==false)throw Exception(r['message']??'Unable to verify policy acceptance.');
      final d=r['data'];
      final pending=d is List?d.whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList():<Map<String,dynamic>>[];
      if(mounted)setState(()=>_pendingPolicies=pending);
      if(pending.isEmpty)await _loadAccountAccess();
    } catch(e) {
      if(SessionStore.instance.current==null){await widget.onSignOut();return;}
      if(mounted)setState(()=>_policyError=friendlyErrorMessage(e));
    } finally { if(mounted)setState(()=>_policyLoading=false); }
  }
  Future<Map<String,dynamic>?> _safeGet(String path) async {
    try{return await widget.apiClient.get(path,authenticated:true);}catch(_){return null;}
  }
  String get _sidebarDisplayName {
    final first = (_sidebarProfile['firstName'] ?? '').toString().trim();
    final last = (_sidebarProfile['lastName'] ?? '').toString().trim();
    final full = [first, last].where((part) => part.isNotEmpty).join(' ');
    if (full.isNotEmpty) return full;
    return widget.session.userName.trim().isEmpty ? 'VedicVivah member' : widget.session.userName.trim();
  }
  Future<void> _loadAccountAccess() async {
    final results=await Future.wait([
      _safeGet('/subscription-plans/my-subscription'),
      _safeGet('/user-profile'),
    ]);
    final subscription=results[0],profile=results[1];
    if(SessionStore.instance.current==null){await widget.onSignOut();return;}
    if(!mounted)return;
    setState((){
      if(subscription!=null){final data=subscription['data'];_subscriptionExpired=data==null||(data is Map&&data['isExpired']==true);}
      if(profile!=null){final data=profile['data'];if(data is Map)_sidebarProfile=Map<String,dynamic>.from(data);final status=data is Map?data['approvalStatus']?.toString()??'Approved':'Approved';_approvalRestricted=status.toLowerCase()!='approved';}
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      UserDashboardScreen(key: _dashboardKey, apiClient: widget.apiClient, session: widget.session, onSignOut: widget.onSignOut, onNavigate: _navigateFromDashboard, onOpenBiodataSection: _openBiodataSection, onOpenMenu: _openSidebar),
      UserToolsScreen(apiClient: widget.apiClient, kind: UserToolKind.notifications, onOpenMenu: _openSidebar),
      UserToolsScreen(apiClient: widget.apiClient, kind: UserToolKind.shortlist, onOpenMenu: _openSidebar, onFindMatches: () => _navigateFromDashboard(10)),
      UserToolsScreen(apiClient: widget.apiClient, kind: UserToolKind.blocked, onOpenMenu: _openSidebar),
      UserToolsScreen(apiClient: widget.apiClient, kind: UserToolKind.reports, onOpenMenu: _openSidebar),
      UserInterestsScreen(apiClient: widget.apiClient, onOpenChat: ()=>_navigateFromDashboard(13), onOpenMenu: _openSidebar, onFindMatches: ()=>_navigateFromDashboard(10)),
      UserWorkspaceScreen(apiClient: widget.apiClient, initialTab: _workspaceInitialTab, initialBiodataSection: _biodataSection, subscriptionExpired: _subscriptionExpired, approvalRestricted: _approvalRestricted, onSubscriptionCheck: (){_loadAccountAccess();}, onOpenMenu: _openSidebar, onWorkspaceTabChanged: (tab){
        if (!mounted || _workspaceInitialTab == tab) return;
        _rememberCurrentLocation();
        setState(() => _workspaceInitialTab = tab);
      }),
      UserAccountPrivacyScreen(apiClient: widget.apiClient, onSignOut: widget.onSignOut, onOpenMenu: _openSidebar),
    ];
    // Main destinations live in an IndexedStack, so route system Back
    // through the shell's own history before allowing the app to close.
    return PopScope(
      canPop: _index == 0 && _navigationHistory.isEmpty,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleBackNavigation();
      },
      child: Scaffold(
      key: _scaffoldKey,
      onDrawerChanged: (isOpened) {
        // Disabled drawer entries cannot be tapped to trigger their own
        // refresh, so re-check approval as soon as the drawer is opened.
        if (isOpened && _approvalRestricted) {
          _loadAccountAccess();
        }
      },
      drawer: _buildSidebar(),
      backgroundColor: AppPalette.background,
      body: Stack(children:[
        if(_policyError!=null)Positioned.fill(child:Scaffold(backgroundColor:AppPalette.background,body:Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
          Container(padding:const EdgeInsets.all(16),decoration:const BoxDecoration(shape:BoxShape.circle,gradient:LinearGradient(colors:[AppPalette.gold,AppPalette.champagne])),child:const Icon(Icons.shield_outlined,size:28,color:AppPalette.darkMaroon)),
          const SizedBox(height:16),
          const Text('Unable to verify required privacy policies.',textAlign:TextAlign.center,style:TextStyle(fontWeight:FontWeight.w700,color:AppPalette.darkMaroon)),
          const SizedBox(height:8),
          Text(_policyError!,textAlign:TextAlign.center,style:const TextStyle(color:AppPalette.secondary)),
          const SizedBox(height:14),
          FilledButton.icon(onPressed:_checkPendingPolicies,icon:const Icon(AppIcons.refresh,size:16,color:Color(0xFFB68A55)),label:const Text('Retry')),
        ]))))),
        if(_policyError==null)IndexedStack(index: _index, children: pages),
        if(_policyError==null&&_policyLoading)Positioned.fill(child:ColoredBox(color:AppPalette.background,child:ListView(padding:const EdgeInsets.all(16),children:const [AdminShimmer(height:120,borderRadius:16),SizedBox(height:14),AdminShimmer(height:80,borderRadius:16),SizedBox(height:14),AdminShimmer(height:80,borderRadius:16)]))),
        if(_policyError==null&&!_policyLoading&&_pendingPolicies.isNotEmpty)Positioned.fill(child:_MandatoryPrivacyGate(api:widget.apiClient,policies:_pendingPolicies,onAccepted:(){setState(()=>_pendingPolicies=[]);_loadAccountAccess();})),
      ]),
      // Drawer is the single navigation surface for the User side (matching
      // AdminShellScreen's drawer-only pattern for a role with this many
      // destinations). A bottomNavigationBar used to render here too, every
      // one of its 8 destinations duplicating a drawer item 1:1 — that was
      // two always-visible nav surfaces for the same set of screens. Every
      // destination below is still reachable from the drawer, so nothing is
      // removed, only the duplicate bottom bar.
      ),
    );
  }
}

class _MandatoryPrivacyGate extends StatefulWidget {
  const _MandatoryPrivacyGate({required this.api,required this.policies,required this.onAccepted});
  final ApiClient api;final List<Map<String,dynamic>> policies;final VoidCallback onAccepted;
  @override State<_MandatoryPrivacyGate> createState()=>_MandatoryPrivacyGateState();
}
class _MandatoryPrivacyGateState extends State<_MandatoryPrivacyGate>{
  final ScrollController controller=ScrollController();
  bool bottom=false,confirmed=false,busy=false;String? error;
  @override void initState(){super.initState();controller.addListener(checkBottom);WidgetsBinding.instance.addPostFrameCallback((_)=>checkBottom());}
  @override void dispose(){controller.removeListener(checkBottom);controller.dispose();super.dispose();}
  void checkBottom(){if(!controller.hasClients)return;final atEnd=controller.position.maxScrollExtent<=1||controller.position.pixels>=controller.position.maxScrollExtent-2;if(atEnd&&!bottom&&mounted)setState(()=>bottom=true);}
  Future<void> accept()async{
    if(!bottom||!confirmed||busy)return;setState(() { busy=true; error=null; });
    try{final accepted=await widget.api.post('/privacy-policy/accept-all',body:{},authenticated:true);if(accepted['success']!=true)throw Exception(accepted['message']??'Policy acceptance was not confirmed.');final r=await widget.api.get('/privacy-policy/pending-acceptance',authenticated:true);if(r['success']!=true)throw Exception(r['message']??'Unable to verify policy acceptance.');final d=r['data'];if(d is List&&d.isNotEmpty)throw Exception('Some required policies are still pending. Please review and accept again.');widget.onAccepted();}
    catch(e){if(mounted)setState(()=>error=friendlyErrorMessage(e));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>PopScope(canPop:false,child:Scaffold(
    backgroundColor:AppPalette.background,
    appBar:BrandAppBar(title:'Review Required Policies',icon:Icons.policy_outlined,automaticallyImplyLeading:false),
    body:SafeArea(child:Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(14,14,14,0),child:Row(children:[const Icon(Icons.info_outline,size:16,color:AppPalette.gold),const SizedBox(width:8),const Expanded(child:Text('Please read all required policies to the end before accepting.',style:TextStyle(color:AppPalette.secondary,fontSize:12)))])),
      Expanded(child:NotificationListener<ScrollNotification>(onNotification:(n){checkBottom();return false;},child:ListView(controller:controller,padding:const EdgeInsets.all(14),children:widget.policies.asMap().entries.map((entry)=>AdminFadeIn(delay:Duration(milliseconds:30*entry.key),child:Container(margin:const EdgeInsets.only(bottom:12),decoration:BoxDecoration(color:AppPalette.surface,borderRadius:BorderRadius.circular(16),border:Border.all(color:AppPalette.border),boxShadow:[BoxShadow(color:AppPalette.darkMaroon.withValues(alpha:.04),blurRadius:8,offset:const Offset(0,3))]),child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(entry.value['title']?.toString()??'Policy',style:const TextStyle(fontWeight:FontWeight.w700,color:AppPalette.darkMaroon,fontSize:18)),const SizedBox(height:8),Text(entry.value['details']?.toString()??'')]))))).toList()))),
      CheckboxListTile(value:confirmed,onChanged:bottom?(v)=>setState(()=>confirmed=v??false):null,title:const Text('I have read and agree to all required policies.'),activeColor:AppPalette.maroon),
      if(error!=null)Padding(padding:const EdgeInsets.all(8),child:Text(error!,style:const TextStyle(color:AppPalette.error))),
      Padding(padding:const EdgeInsets.all(14),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:busy||!bottom||!confirmed?null:accept,icon:const Icon(AppIcons.taskDone,size:17,color:Color(0xFF287A55)),label:Text(busy?'Submitting...':'Accept all policies')))),
    ])),
  ));
}

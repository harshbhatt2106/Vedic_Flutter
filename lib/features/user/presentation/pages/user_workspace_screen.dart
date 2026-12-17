import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../../../core/widgets/brand_app_bar.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/app_icons.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/widgets/premium_select_field.dart';
import '../../../../core/widgets/top_toast.dart';
import '../../../../core/notifications/push_notification_router.dart';
import '../../../admin/presentation/widgets/admin_motion.dart';
import 'user_photos_screen.dart';
import '../../../../core/storage/session_store.dart';
import 'user_contacts_mentor_screen.dart';
import 'user_profile_editor_screen.dart';
import 'payment_checkout_screen.dart';
import '../../domain/marital_status.dart';
import '../../data/chat_realtime_service.dart';
import '../widgets/user_design_system.dart';
import '../../../../core/errors/friendly_error_message.dart';

class UserWorkspaceScreen extends StatefulWidget {
  const UserWorkspaceScreen(
      {super.key,
      required this.apiClient,
      this.initialTab = 0,
      this.initialBiodataSection,
      this.subscriptionExpired = false,
      this.approvalRestricted = false,
      this.onSubscriptionCheck,
      required this.onOpenMenu,
      this.onWorkspaceTabChanged});
  final ApiClient apiClient;
  final int initialTab;
  // Forwarded to the embedded UserProfileEditorScreen so the dashboard's
  // "what's missing" chips can open My Profile / Biodata straight to the
  // relevant section instead of wherever the editor was last left.
  final String? initialBiodataSection;
  final VoidCallback onOpenMenu;
  final ValueChanged<int>? onWorkspaceTabChanged;
  final bool subscriptionExpired, approvalRestricted;
  final VoidCallback? onSubscriptionCheck;
  @override
  State<UserWorkspaceScreen> createState() => _UserWorkspaceScreenState();
}

class _UserWorkspaceScreenState extends State<UserWorkspaceScreen>
    with SingleTickerProviderStateMixin {
  late final TabController tabs;
  final GlobalKey<UserProfileEditorScreenState> _profileEditorKey =
      GlobalKey<UserProfileEditorScreenState>();
  // Tab 1 is Biodata, tab 4 is Support - the only two workspace tabs that stay
  // open while the profile is pending/rejected (matches Web's
  // ALLOWED_WHEN_PENDING, see user_panel_shell.dart's _selectPanel). Once the
  // plan/free trial expires, only tab 5 (Subscription) stays open - matches
  // Web's ALLOWED_WHEN_EXPIRED = ['/plans'].
  bool _restrictedTabAllowed(int index) => index == 1 || index == 4;
  int get _forcedTabWhenRestricted => widget.subscriptionExpired ? 5 : 1;
  bool _tabAllowedNow(int index) => widget.subscriptionExpired
      ? index == 5
      : !widget.approvalRestricted || _restrictedTabAllowed(index);
  @override
  void initState() {
    super.initState();
    final requestedInitial = widget.initialTab.clamp(0, 7).toInt();
    final initial = _tabAllowedNow(requestedInitial)
        ? requestedInitial
        : _forcedTabWhenRestricted;
    tabs = TabController(length: 8, initialIndex: initial, vsync: this)
      ..addListener(_handleTabChange);
  }

  void _handleTabChange() {
    if (tabs.indexIsChanging) return;
    if (mounted) setState(() {});
    if (tabs.index == 1)
      _profileEditorKey.currentState?.refreshReferenceCount();
    widget.onWorkspaceTabChanged?.call(tabs.index);
    if (tabs.index == 5) widget.onSubscriptionCheck?.call();
  }

  @override
  void didUpdateWidget(covariant UserWorkspaceScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_tabAllowedNow(tabs.index)) {
      tabs.animateTo(_forcedTabWhenRestricted);
    } else if (oldWidget.initialTab != widget.initialTab &&
        !widget.approvalRestricted &&
        !widget.subscriptionExpired) {
      tabs.animateTo(widget.initialTab.clamp(0, 7).toInt());
    }
  }

  @override
  void dispose() {
    tabs.removeListener(_handleTabChange);
    tabs.dispose();
    super.dispose();
  }

  Widget _tab(String kind, Widget child) {
    // 'plans' is never blocked by approval-restriction: a pending-approval
    // member with an expired plan still needs to reach Subscription/renew,
    // otherwise it gets covered here by the "awaiting approval" placeholder
    // instead of showing the page they were just routed to.
    final blocked = (widget.subscriptionExpired && kind != 'plans') ||
        (widget.approvalRestricted &&
            const {'discover', 'messages', 'mentor'}.contains(kind));
    if (!blocked) return child;
    final expired = widget.subscriptionExpired;
    return Center(
        child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.lock_outline,
                  size: 42, color: AppPalette.maroon),
              const SizedBox(height: 12),
              Text(
                  expired
                      ? 'Your subscription has expired.'
                      : 'Your profile is awaiting approval.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppPalette.darkMaroon)),
              const SizedBox(height: 8),
              Text(
                  expired
                      ? 'Renew your plan to continue discovering profiles and messaging.'
                      : 'This section becomes available after your profile is approved.',
                  textAlign: TextAlign.center),
            ])));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: BrandAppBar(
          title: const [
            'Find Matches',
            'My Profile',
            'Photos',
            'Messages',
            'Support',
            'Membership',
            'Reference Contacts',
            'Mentor'
          ][tabs.index],
          icon: const [
            Icons.search_rounded,
            Icons.person_outline_rounded,
            Icons.photo_library_outlined,
            Icons.chat_bubble_outline_rounded,
            Icons.support_agent_outlined,
            Icons.workspace_premium_outlined,
            Icons.contacts_outlined,
            Icons.support_agent_rounded
          ][tabs.index],
          leading: IconButton(
              tooltip: 'Open navigation menu',
              onPressed: widget.onOpenMenu,
              icon: const Icon(Icons.menu_rounded, color: AppPalette.surface)),
        ),
        body: TabBarView(
            controller: tabs,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _tab(
                  'discover',
                  _WorkspaceTab(
                      api: widget.apiClient,
                      kind: 'discover',
                      onOpenMessages: () => tabs.animateTo(3))),
              UserProfileEditorScreen(
                  key: _profileEditorKey,
                  apiClient: widget.apiClient,
                  initialSection: widget.initialBiodataSection,
                  onOpenReferences: () => tabs.animateTo(6),
                  onOpenPhotos: () => tabs.animateTo(2)),
              UserPhotosScreen(apiClient: widget.apiClient),
              _tab('messages',
                  _WorkspaceTab(api: widget.apiClient, kind: 'messages')),
              _WorkspaceTab(api: widget.apiClient, kind: 'support'),
              _tab(
                  'plans', _WorkspaceTab(api: widget.apiClient, kind: 'plans')),
              UserReferencesScreen(apiClient: widget.apiClient),
              _tab('mentor', UserMentorScreen(apiClient: widget.apiClient)),
            ]),
      );
}

class _WorkspaceTab extends StatefulWidget {
  const _WorkspaceTab(
      {required this.api, required this.kind, this.onOpenMessages});
  final ApiClient api;
  final String kind;
  final VoidCallback? onOpenMessages;
  @override
  State<_WorkspaceTab> createState() => _WorkspaceTabState();
}

class _WorkspaceTabState extends State<_WorkspaceTab>
    with WidgetsBindingObserver {
  bool loading = true, working = false;
  String? error, notice;
  // Guards against two overlapping load() calls (e.g. a second pull-to-refresh
  // fired before the first finished) both mutating _adCardKeys/discoverAds at
  // once - without this, both builds can assign the same ad's GlobalKey to two
  // different widgets in the same frame, which Flutter treats as a fatal
  // "GlobalKey reparenting" error, not just stale data.
  int _loadGeneration = 0;
  List<Map<String, dynamic>> items = [];
  int? conversationsTotal;
  bool loadingMoreConversations = false;
  static const conversationsPageSize = 50;
  List<Map<String, dynamic>> connections = [];
  Map<String, dynamic> data = {};
  final a = TextEditingController(),
      b = TextEditingController(),
      c = TextEditingController(),
      d = TextEditingController(),
      e = TextEditingController();
  final Map<String, List<Map<String, dynamic>>> prefOptions = {};
  final Set<String> _loadingPreferenceOptions = {};
  final Map<String, String> _preferenceOptionErrors = {};
  final Map<String, int> _preferenceOptionTokens = {};
  final Map<String, TextEditingController> prefFields = {
    for (final k in [
      'minHeightFeet',
      'minHeightInches',
      'maxHeightFeet',
      'maxHeightInches',
      'religionId',
      'casteId',
      'subCasteId',
      'motherTongue',
      'educationFieldId',
      'courseId',
      'qualificationId',
      'occupationId',
      'professionId',
      'workType',
      'minYearlyIncome',
      'maxYearlyIncome',
      'countryId',
      'stateId',
      'cityId'
    ])
      k: TextEditingController()
  };
  bool _discoveryOptionsLoaded = false, _discoverPreferencesLoaded = false;
  final Map<String, List<Map<String, dynamic>>> discoveryOptions = {};
  final Set<String> _loadingDiscoveryOptions = {};
  final Map<String, String> _discoveryOptionErrors = {};
  final Map<String, int> _discoveryOptionTokens = {};
  final Set<String> shortlistedIds = {};
  final Map<String, String> interestStatuses = {};
  final Map<String, String> interestIds = {};
  final Set<String> _pendingInterest = {};
  final Map<String, Uint8List> discoveryAvatars = {};
  final Map<String, Uint8List> conversationAvatars = {};
  StateSetter? _discoverModalSetState;
  String? filterValidationError;
  final Map<String, TextEditingController> filters = {
    for (final k in [
      'religionId',
      'casteId',
      'subCasteId',
      'preferredGender',
      'maritalStatus',
      'motherTongue',
      'education',
      'profession',
      'minYearlyIncome',
      'maxYearlyIncome',
      'minHeightFeet',
      'minHeightInches',
      'maxHeightFeet',
      'maxHeightInches',
      'countryId',
      'stateId',
      'cityId',
      'educationFieldId',
      'courseId',
      'qualificationId',
      'occupationId',
      'professionId',
      'workType'
    ])
      k: TextEditingController()
  };
  final Set<int> selectedFilterHobbyIds = {}, selectedFilterHabitIds = {};
  final Set<int> selectedPrefHobbyIds = {}, selectedPrefHabitIds = {};
  // Mirrors PartnerPreferencesPage.tsx: an admin-wide setting that, when on,
  // hides the Age filter entirely (age matching becomes automatic) instead
  // of letting each member pick their own age range.
  bool adminAgeGapEnabled = true;
  // Captured from the saved /partner-preferences so Apply/Clear can write
  // them straight back without erasing the optimistic-concurrency token or
  // a field (additionalRequirements) this sheet has no control for.
  String? _discoverRowVersion;
  String? _discoverAdditionalRequirements;
  int discoverPage = 1, totalPages = 1, totalCount = 0;
  // Mirrors DiscoverPage.tsx's isDefaultFilters()/idle PageState: Web never
  // calls the discover API until the member actually applies a filter -
  // with nothing set it shows a "Set your preferences" prompt instead of
  // suggesting profiles. preferredGender is excluded here because it is
  // always auto-filled with the member's opposite gender (see
  // _loadSavedDiscoverPreferences), not something the member chose.
  bool discoverIdle = true;
  // No fixed "every 4th profile" - the gap is however many eligible ads there
  // currently are versus how many profiles are on screen, mirrors Web's
  // PartnerPreferencesPage.tsx computeAdSlotPositions exactly.
  List<Map<String, dynamic>> discoverAds = [];
  final Map<String, Uint8List> discoverAdPhotos = {};
  Map<int, List<int>> discoverAdSlotMap = {};
  // One ad slot's view counts once, the first time it actually scrolls into
  // the viewport - not the moment it's fetched, and not again if the member
  // scrolls past it and back. Mirrors Web's IntersectionObserver approach,
  // since Flutter has no such built-in: checked on every scroll notification
  // and once right after ads finish loading (for ones already on screen).
  final Map<String, GlobalKey<_AdCardState>> _adCardKeys = {};
  final Set<String> _countedAdImpressions = {};

  // The whole discover() list - profiles and every ad slot - is built eagerly
  // (not a lazy ListView.builder), so without this check every video ad on
  // the page would start autoplaying with sound the instant the list
  // renders, however far down the page it is - several playing at once,
  // overlapping each other's audio. A video ad's controller only actually
  // plays while its own card is really on screen; everywhere else it's kept
  // paused, exactly mirroring the impression-counting visibility check
  // already done in this same pass.
  void _checkAdVisibility() {
    if (!mounted) return;
    final screenHeight = MediaQuery.sizeOf(context).height;
    for (final entry in _adCardKeys.entries) {
      final slotKey = entry.key;
      final renderObject = entry.value.currentContext?.findRenderObject();
      if (renderObject is! RenderBox || !renderObject.attached) continue;
      final topLeft = renderObject.localToGlobal(Offset.zero);
      final cardHeight = renderObject.size.height;
      final visibleTop = topLeft.dy.clamp(0.0, screenHeight);
      final visibleBottom = (topLeft.dy + cardHeight).clamp(0.0, screenHeight);
      final visibleHeight = (visibleBottom - visibleTop).clamp(0.0, cardHeight);
      final isVisible = cardHeight > 0 && visibleHeight / cardHeight >= 0.5;
      entry.value.currentState?.setVisible(isVisible);
      if (!isVisible || _countedAdImpressions.contains(slotKey)) continue;
      _countedAdImpressions.add(slotKey);
      final campaignId = slotKey.split('|').last;
      final isVideo = entry.value.currentState?.isShowingVideo ?? false;
      widget.api
          .post('/advertisements/campaigns/$campaignId/impression',
              body: {'isVideo': isVideo}, authenticated: true)
          .catchError((_) {
        _countedAdImpressions.remove(slotKey);
        return <String, dynamic>{};
      });
    }
  }

  /// Mirrors Web's computeAdSlotPositions: which profile index (0-based) each
  /// ad (by its index in the served list) should render right after. More
  /// ads than profiles: one ad after every single profile already uses up
  /// every available gap, so leftover ads simply aren't shown on this page
  /// rather than piling several together after the last profile - the
  /// serve-time rotation (least-recently-served first) means they'll get
  /// their turn on a later page or visit instead. Otherwise: one ad every
  /// floor(profileCount / adCount) profiles.
  static Map<int, List<int>> _computeAdSlotMap(int profileCount, int adCount) {
    final result = <int, List<int>>{};
    if (profileCount <= 0 || adCount <= 0) return result;
    final effectiveAdCount = adCount > profileCount ? profileCount : adCount;
    final interval = profileCount ~/ effectiveAdCount;
    void place(int adIndex, int profileIndex) {
      result.putIfAbsent(profileIndex, () => []).add(adIndex);
    }

    for (var slot = 1; slot <= effectiveAdCount; slot++) {
      place(
          slot - 1,
          (slot * interval > profileCount ? profileCount : slot * interval) -
              1);
    }
    return result;
  }

  bool _discoverFiltersAreDefault() {
    for (final controller in [a, b, c]) {
      if (controller.text.trim().isNotEmpty) return false;
    }
    for (final entry in filters.entries) {
      if (entry.key == 'preferredGender') continue;
      final value = entry.value.text.trim();
      if (value.isNotEmpty && value != 'Any') return false;
    }
    return selectedFilterHobbyIds.isEmpty && selectedFilterHabitIds.isEmpty;
  }

  String choice = '', marital = '';
  bool _refreshingInterests = false;
  @override
  void initState() {
    super.initState();
    load();
    if (widget.kind == 'discover') {
      WidgetsBinding.instance.addObserver(this);
      PushNotificationRouter.foregroundRefresh.addListener(_onForegroundPush);
    }
  }

  @override
  void dispose() {
    if (widget.kind == 'discover') {
      WidgetsBinding.instance.removeObserver(this);
      PushNotificationRouter.foregroundRefresh
          .removeListener(_onForegroundPush);
    }
    for (final x in [a, b, c, d, e, ...filters.values, ...prefFields.values]) {
      x.dispose();
    }
    super.dispose();
  }

  // Reloads Discover's own interest statuses the instant the other side's
  // accept/reject push arrives, instead of waiting for a manual refresh -
  // mirrors the same fix on the Interests screen. A lightweight dedicated
  // refresh (not the full load()) so it doesn't flash the loading skeleton
  // or re-run the profile search/ad slots while browsing.
  void _onForegroundPush() {
    final type = PushNotificationRouter.foregroundRefresh.value?.toLowerCase();
    if (type == null || !type.startsWith('interest')) return;
    _refreshDiscoverInterestsOnly();
  }

  // Fallback for a push missed entirely (app backgrounded/killed when it
  // arrived) - a fresh pull on resume, without a recurring poll otherwise.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshDiscoverInterestsOnly();
  }

  Future<void> _refreshDiscoverInterestsOnly() async {
    if (_refreshingInterests || !mounted || discoverIdle) return;
    _refreshingInterests = true;
    try {
      final sent = await widget.api.get('/interests/sent', authenticated: true);
      final sentList = sent['data'];
      if (sentList is List) {
        for (final entry in sentList.whereType<Map>()) {
          final targetId = (entry['userId'] ?? '').toString();
          final interestId = (entry['id'] ?? '').toString();
          final status = (entry['status'] ?? '').toString();
          if (targetId.isEmpty) continue;
          interestStatuses[targetId] = status;
          if (interestId.isNotEmpty) interestIds[targetId] = interestId;
        }
      }
      final received =
          await widget.api.get('/interests/received', authenticated: true);
      final receivedList = received['data'];
      if (receivedList is List) {
        for (final entry in receivedList.whereType<Map>()) {
          final targetId = (entry['userId'] ?? '').toString();
          final status = (entry['status'] ?? '').toString();
          if (targetId.isEmpty || status != 'Accepted') continue;
          interestStatuses[targetId] = 'Accepted';
        }
      }
      if (mounted) setState(() {});
    } catch (_) {
      // Leave the last known statuses on screen rather than clearing them.
    } finally {
      _refreshingInterests = false;
    }
  }

  Future<void> load() async {
    if (!mounted) return;
    final generation = ++_loadGeneration;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      if (widget.kind == 'discover') {
        if (!_discoverPreferencesLoaded) await _loadSavedDiscoverPreferences();
        if (!_discoveryOptionsLoaded) {
          await _loadDiscoveryOptions();
          _discoveryOptionsLoaded = true;
          try {
            final shortlist =
                await widget.api.get('/shortlists', authenticated: true);
            final values = shortlist['data'];
            if (values is List) {
              shortlistedIds.addAll(values
                  .whereType<Map>()
                  .map((x) => (x['shortlistedUserId'] ?? '').toString())
                  .where((x) => x.isNotEmpty));
            }
          } catch (_) {}
        }
        if (_discoverFiltersAreDefault()) {
          // Matches Web's idle PageState: stay empty until a filter is applied.
          discoverIdle = true;
          items = [];
          totalPages = 1;
          totalCount = 0;
        } else {
          discoverIdle = false;
          final params = <String, String>{
            'pageNumber': discoverPage.toString(),
            'pageSize': '20'
          };
          for (final entry in {'search': a, 'minAge': b, 'maxAge': c}.entries) {
            if (entry.value.text.trim().isNotEmpty)
              params[entry.key] = entry.value.text.trim();
          }
          for (final entry in filters.entries) {
            final value = entry.value.text.trim();
            if (value.isEmpty) continue;
            // 'Any' is a UI-only sentinel meaning "no filter" (matches Web, which
            // omits the param entirely rather than sending the literal word).
            if (value == 'Any') continue;
            if (entry.key == 'minYearlyIncome' ||
                entry.key == 'maxYearlyIncome') {
              final lpa = num.tryParse(value);
              if (lpa != null)
                params[entry.key] = (lpa * 100000).round().toString();
              continue;
            }
            params[entry.key] = value;
          }
          if (selectedFilterHobbyIds.isNotEmpty)
            params['hobbyIds'] = selectedFilterHobbyIds.join(',');
          if (selectedFilterHabitIds.isNotEmpty)
            params['habitIds'] = selectedFilterHabitIds.join(',');
          final query = Uri(queryParameters: params).query;
          final r = await widget.api
              .get('/user-profile/discover?' + query, authenticated: true);
          final raw = r['data'];
          final list = raw is Map ? raw['items'] : raw;
          final next = list is List
              ? list
                  .whereType<Map>()
                  .map((x) => Map<String, dynamic>.from(x))
                  .toList()
              : <Map<String, dynamic>>[];
          items = next;
          totalPages =
              (raw is Map ? (raw['totalPages'] as num?)?.toInt() : null) ?? 1;
          totalCount =
              (raw is Map ? (raw['totalCount'] as num?)?.toInt() : null) ??
                  next.length;
          // One bulk fetch of interests I've sent instead of one status call per
          // profile - also gives us the interestId each card needs to withdraw.
          try {
            final sent =
                await widget.api.get('/interests/sent', authenticated: true);
            final sentList = sent['data'];
            if (sentList is List) {
              for (final entry in sentList.whereType<Map>()) {
                final targetId = (entry['userId'] ?? '').toString();
                final interestId = (entry['id'] ?? '').toString();
                final status = (entry['status'] ?? '').toString();
                if (targetId.isEmpty) continue;
                interestStatuses[targetId] = status;
                if (interestId.isNotEmpty) interestIds[targetId] = interestId;
              }
            }
          } catch (_) {}
          // Also merge in interests I *received* and accepted - mirrors Web's
          // acceptedUserIds (built from both directions): without this, a
          // profile whose interest I accepted via the Interests screen still
          // showed an active "Send interest" button here instead of Connected.
          try {
            final received = await widget.api
                .get('/interests/received', authenticated: true);
            final receivedList = received['data'];
            if (receivedList is List) {
              for (final entry in receivedList.whereType<Map>()) {
                final targetId = (entry['userId'] ?? '').toString();
                final status = (entry['status'] ?? '').toString();
                if (targetId.isEmpty || status != 'Accepted') continue;
                interestStatuses[targetId] = 'Accepted';
              }
            }
          } catch (_) {}
          await Future.wait(next.map((profile) async {
            final userId =
                (profile['userId'] ?? profile['id'] ?? '').toString();
            if (userId.isEmpty) return;
            try {
              discoveryAvatars[userId] = await widget.api.getBytes(
                  '/user-profile/$userId/primary-photo',
                  authenticated: true);
            } catch (_) {}
          }));
          // A newer load() call has started since this one began (e.g. a
          // second pull-to-refresh) - let that one own _adCardKeys/items from
          // here on, instead of both calls racing to mutate and rebuild with
          // the same ad GlobalKeys in the same frame.
          if (generation != _loadGeneration) return;
          _adCardKeys.clear();
          _countedAdImpressions.clear();
          var eligibleAdCount = 0;
          try {
            final countRes = await widget.api
                .get('/advertisements/eligible-count', authenticated: true);
            final countData = countRes['data'];
            eligibleAdCount = countData is Map
                ? ((countData['count'] as num?)?.toInt() ?? 0)
                : 0;
          } catch (_) {}
          if (eligibleAdCount <= 0) {
            discoverAds = [];
            discoverAdSlotMap = {};
          } else {
            // Fetched sequentially, not in parallel: /serve rotates fairly by
            // least-recently-served, so calling it this many times in a row
            // naturally cycles through every eligible ad exactly once. Never
            // fetches more than there are profile slots to place them after -
            // see _computeAdSlotMap - so a quiet page with few profiles but
            // many eligible campaigns doesn't fetch ads it won't show.
            final adsToFetch =
                eligibleAdCount > next.length ? next.length : eligibleAdCount;
            final fetched = <Map<String, dynamic>>[];
            for (var i = 0; i < adsToFetch; i++) {
              try {
                final res = await widget.api
                    .get('/advertisements/serve', authenticated: true);
                final ad = res['data'];
                if (ad is! Map) continue;
                final adMap = Map<String, dynamic>.from(ad);
                final campaignId = (adMap['campaignId'] ?? '').toString();
                final photoUrl = adMap['photoUrl']?.toString();
                // Fetched whenever present, even alongside a video for the
                // same campaign: the photo is only actually displayed as a
                // fallback (see _AdCardState) if the video fails to load, or
                // as the primary media when the server's preferVideo is
                // false - never shown first and then swapped for the video.
                if (campaignId.isNotEmpty &&
                    photoUrl != null &&
                    !discoverAdPhotos.containsKey(campaignId)) {
                  try {
                    discoverAdPhotos[campaignId] = await widget.api
                        .getBytes(photoUrl, authenticated: true);
                  } catch (_) {}
                }
                fetched.add(adMap);
              } catch (_) {}
            }
            discoverAds = fetched;
            discoverAdSlotMap =
                _computeAdSlotMap(next.length, discoverAds.length);
          }
        }
      } else if (widget.kind == 'profile') {
        final r = await widget.api.get('/user-profile', authenticated: true);
        final raw = r['data'];
        if (raw is Map) {
          data = Map<String, dynamic>.from(raw);
          a.text = data['firstName']?.toString() ?? '';
          b.text = data['lastName']?.toString() ?? '';
          c.text = data['dateOfBirth']?.toString().split('T').first ?? '';
          d.text = data['gender']?.toString() ?? '';
          e.text = data['aboutMe']?.toString() ?? '';
        }
      } else if (widget.kind == 'preferences') {
        final results = await Future.wait([
          widget.api.get('/partner-preferences', authenticated: true),
          widget.api
              .get('/user-profile', authenticated: true)
              .catchError((_) => <String, dynamic>{'data': null}),
          widget.api
              .get('/public/discovery-settings')
              .catchError((_) => <String, dynamic>{'data': null}),
        ]);
        final discoverySettings = results[2]['data'];
        adminAgeGapEnabled = discoverySettings is Map
            ? discoverySettings['discoverAgeGapEnabled'] != false
            : true;
        final raw = results[0]['data'], profile = results[1]['data'];
        final ownGender = profile is Map ? profile['gender']?.toString() : '';
        final opposite = ownGender == 'Male'
            ? 'Female'
            : ownGender == 'Female'
                ? 'Male'
                : '';
        choice = raw is Map
            ? (raw['preferredGender']?.toString() ?? opposite)
            : opposite;
        if (raw is Map) {
          data = Map<String, dynamic>.from(raw);
          marital = data['maritalStatus']?.toString() ?? '';
          final age = data['age'];
          if (age is Map) {
            final min = (age['minAge'] as num?)?.toInt(),
                max = (age['maxAge'] as num?)?.toInt();
            a.text = min == 21 && max == 35 ? '' : min?.toString() ?? '';
            b.text = min == 21 && max == 35 ? '' : max?.toString() ?? '';
          }
          c.text = data['additionalRequirements']?.toString() ?? '';
          for (final group in ['height', 'community', 'career', 'location']) {
            final value = data[group];
            if (value is Map) {
              for (final entry in value.entries) {
                if (prefFields.containsKey(entry.key))
                  prefFields[entry.key]!.text = entry.value?.toString() ?? '';
              }
            }
          }
          final height = data['height'];
          if (height is Map) {
            prefFields['minHeightFeet']!.text =
                height['minFeet']?.toString() ?? '';
            prefFields['minHeightInches']!.text =
                height['minInches']?.toString() ?? '';
            prefFields['maxHeightFeet']!.text =
                height['maxFeet']?.toString() ?? '';
            prefFields['maxHeightInches']!.text =
                height['maxInches']?.toString() ?? '';
          }
          selectedPrefHobbyIds.clear();
          selectedPrefHabitIds.clear();
          final lifestyle = data['lifestyle'];
          if (lifestyle is Map) {
            final hobbies = lifestyle['hobbyIds'];
            if (hobbies is List)
              selectedPrefHobbyIds
                  .addAll(hobbies.whereType<num>().map((x) => x.toInt()));
            final habits = lifestyle['habitIds'];
            if (habits is List)
              selectedPrefHabitIds
                  .addAll(habits.whereType<num>().map((x) => x.toInt()));
          }
        }
        await _loadPreferenceOptions();
      } else if (widget.kind == 'messages') {
        final r = await widget.api.get('/conversations', authenticated: true);
        final raw = r['data'];
        items = raw is List
            ? raw
                .whereType<Map>()
                .map((x) => Map<String, dynamic>.from(x))
                .toList()
            : [];
        conversationsTotal = (r['totalCount'] as num?)?.toInt() ?? items.length;
        for (final c in items) {
          final otherUserId = (c['otherUserId'] ?? '').toString();
          if (otherUserId.isEmpty ||
              conversationAvatars.containsKey(otherUserId)) continue;
          unawaited(widget.api
              .getBytes('/user-profile/$otherUserId/primary-photo',
                  authenticated: true)
              .then((bytes) {
            if (mounted)
              setState(() => conversationAvatars[otherUserId] = bytes);
          }).catchError((_) {}));
        }
      } else if (widget.kind == 'support') {
        final r = await widget.api.get('/support/tickets', authenticated: true);
        final raw = r['data'];
        items = raw is List
            ? raw
                .whereType<Map>()
                .map((x) => Map<String, dynamic>.from(x))
                .toList()
            : [];
      } else {
        final r = await Future.wait([
          widget.api.get('/subscription-plans', authenticated: true),
          widget.api
              .get('/subscription-plans/my-subscription', authenticated: true)
        ]);
        final raw = r[0]['data'];
        items = raw is List
            ? raw
                .whereType<Map>()
                .map((x) => Map<String, dynamic>.from(x))
                .toList()
            : [];
        final sub = r[1]['data'];
        data = sub is Map ? Map<String, dynamic>.from(sub) : {};
      }
    } catch (ex) {
      if (generation == _loadGeneration) error = friendlyErrorMessage(ex);
    } finally {
      // A stale call (superseded mid-flight, see the discover-branch check
      // above) must not flip loading back off while the newer call it lost
      // to is still running.
      if (mounted && generation == _loadGeneration) setState(() => loading = false);
    }
  }

  Future<void> refresh() async {
    if (widget.kind == 'discover') {
      discoverPage = 1;
    }
    await load();
  }

  Future<void> loadMoreConversations() async {
    if (!mounted) return;
    setState(() => loadingMoreConversations = true);
    try {
      final nextPage = (items.length / conversationsPageSize).floor() + 1;
      final r = await widget.api.get(
          '/conversations?page=$nextPage&pageSize=$conversationsPageSize',
          authenticated: true);
      final raw = r['data'];
      final more = raw is List
          ? raw.whereType<Map>().map((x) => Map<String, dynamic>.from(x)).toList()
          : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() {
        items = [...items, ...more];
        conversationsTotal = (r['totalCount'] as num?)?.toInt() ?? conversationsTotal;
      });
      for (final c in more) {
        final otherUserId = (c['otherUserId'] ?? '').toString();
        if (otherUserId.isEmpty || conversationAvatars.containsKey(otherUserId)) continue;
        unawaited(widget.api
            .getBytes('/user-profile/$otherUserId/primary-photo', authenticated: true)
            .then((bytes) {
          if (mounted) setState(() => conversationAvatars[otherUserId] = bytes);
        }).catchError((_) {}));
      }
    } catch (_) {
      /* keep the already-shown list; a transient failure here isn't worth an error screen */
    } finally {
      if (mounted) setState(() => loadingMoreConversations = false);
    }
  }

  Future<void> run(Future<void> Function() action) async {
    if (!mounted) return;
    setState(() {
      working = true;
      error = null;
      notice = null;
    });
    try {
      await action();
    } catch (ex) {
      if (mounted)
        setState(
            () => error = friendlyErrorMessage(ex));
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Widget field(String label, TextEditingController controller,
          {int lines = 1, TextInputType? keyboard}) =>
      Padding(
          padding: const EdgeInsets.only(bottom: 11),
          child: TextField(
              controller: controller,
              maxLines: lines,
              keyboardType: keyboard,
              decoration: InputDecoration(labelText: label, filled: true)));
  Widget panel(Widget child, {int delay = 0, Key? key}) => AdminFadeIn(
        key: key,
        delay: Duration(milliseconds: delay),
        child: UserSurfaceCard(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(15),
            child: child),
      );
  Widget button(String label, VoidCallback fn) => SizedBox(
      width: double.infinity,
      child: FilledButton(
          onPressed: working ? null : fn,
          child: working
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : Text(label)));
  Widget _banner(String text, Color color, IconData icon) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: color.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: .25))),
      child: Row(children: [
        Icon(icon, color: color, size: 19),
        const SizedBox(width: 9),
        Expanded(
            child: Text(text, style: TextStyle(color: color, fontSize: 12)))
      ]));
  Widget get alerts => Column(children: [
        if (error != null)
          _banner(error!, AppPalette.error, Icons.error_outline),
        if (notice != null)
          _banner(notice!, const Color(0xFF287A55), AppIcons.taskDone)
      ]);
  Widget sectionLabel(String text) => Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 6),
      child: Text(text,
          style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: AppPalette.maroon,
              fontSize: 13)));
  Widget lifestyleChips(
          String label, List<Map<String, dynamic>> list, Set<int> selected,
          {bool loading = false}) =>
      Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppPalette.secondary)),
            const SizedBox(height: 8),
            if (loading)
              const AdminShimmer(height: 36, borderRadius: 18)
            else if (list.isEmpty)
              Text('No $label options are available.',
                  style: const TextStyle(
                      color: AppPalette.secondary, fontSize: 12))
            else
              Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: list.map((x) {
                    final id = (x['id'] as num).toInt();
                    final name = x['name'].toString();
                    final isSelected = selected.contains(id);
                    return FilterChip(
                        label: Text(name),
                        selected: isSelected,
                        selectedColor: AppPalette.champagne,
                        checkmarkColor: AppPalette.darkMaroon,
                        onSelected: (v) => setState(() {
                              if (v) {
                                selected.add(id);
                              } else {
                                selected.remove(id);
                              }
                              _discoverModalSetState?.call(() {});
                            }));
                  }).toList()),
          ]));
  @override
  Widget build(BuildContext context) {
    if (loading)
      return ListView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 30),
          children: const [
            AdminShimmer(height: 28, width: 160, borderRadius: 8),
            SizedBox(height: 16),
            AdminShimmer(height: 120, borderRadius: 16),
            SizedBox(height: 12),
            AdminShimmer(height: 120, borderRadius: 16),
            SizedBox(height: 12),
            AdminShimmer(height: 120, borderRadius: 16)
          ]);
    if (widget.kind == 'discover')
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkAdVisibility());
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (widget.kind == 'discover') _checkAdVisibility();
        return false;
      },
      child: RefreshIndicator(
          color: AppPalette.maroon,
          onRefresh: refresh,
          child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 30),
              children: [
                alerts,
                if (widget.kind == 'discover') ...discover(),
                if (widget.kind == 'profile') ...profile(),
                if (widget.kind == 'preferences') ...preferences(),
                if (widget.kind == 'messages') ...messages(),
                if (widget.kind == 'support') ...support(),
                if (widget.kind == 'plans') ...plans(),
              ])),
    );
  }

  Widget filterField(String label, String key, {bool numeric = false}) {
    const ids = {
      'religionId',
      'casteId',
      'subCasteId',
      'educationFieldId',
      'courseId',
      'qualificationId',
      'occupationId',
      'professionId',
      'countryId',
      'stateId',
      'cityId'
    };
    const parentKeys = <String, String>{
      'casteId': 'religionId',
      'subCasteId': 'casteId',
      'courseId': 'qualificationId',
      'educationFieldId': 'courseId',
      'professionId': 'occupationId',
      'stateId': 'countryId',
      'cityId': 'stateId'
    };
    if (ids.contains(key)) {
      final list = discoveryOptions[key] ?? const <Map<String, dynamic>>[];
      final current = int.tryParse(filters[key]!.text);
      final value = list.any((x) => (x['id'] as num?)?.toInt() == current)
          ? current
          : null;
      final parent = parentKeys[key];
      final parentReady =
          parent == null || filters[parent]!.text.trim().isNotEmpty;
      return PremiumSelectField<int>(
        label: label,
        value: value,
        compact: true,
        enabled: parentReady,
        loading: _loadingDiscoveryOptions.contains(key),
        errorText: _discoveryOptionErrors[key],
        options: list
            .map((x) => PremiumSelectOption<int>(
                value: (x['id'] as num).toInt(), label: x['name'].toString()))
            .toList(),
        onChanged: parentReady
            ? (v) => _changeDiscoverFilter(key, v?.toString())
            : null,
        emptyText:
            _discoveryOptionErrors[key] ?? 'No $label options are available.',
      );
    }
    if (key == 'motherTongue') {
      final list = discoveryOptions[key] ?? const <Map<String, dynamic>>[];
      final current = filters[key]!.text;
      return PremiumSelectField<String>(
        label: label,
        value:
            list.any((x) => x['name']?.toString() == current) ? current : null,
        compact: true,
        loading: _loadingDiscoveryOptions.contains(key),
        errorText: _discoveryOptionErrors[key],
        options: list
            .map((x) => PremiumSelectOption<String>(
                value: x['name'].toString(), label: x['name'].toString()))
            .toList(),
        onChanged: (v) => _changeDiscoverFilter(key, v),
        emptyText: _discoveryOptionErrors[key] ??
            'No mother tongue options are available.',
      );
    }
    if (key == 'preferredGender' || key == 'maritalStatus') {
      final choices = key == 'preferredGender'
          ? ['Male', 'Female', 'Any']
          : [...kMaritalStatusOptions, 'Any'];
      final current = filters[key]!.text;
      return PremiumSelectField<String>(
        label: label,
        value: choices.contains(current) ? current : null,
        compact: true,
        options: choices
            .map((x) => PremiumSelectOption<String>(
                value: x, label: kMaritalStatusLabels[x] ?? x))
            .toList(),
        onChanged: (v) => _changeDiscoverFilter(key, v),
      );
    }
    return TextField(
      controller: filters[key],
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      decoration: InputDecoration(
          labelText: label,
          filled: true,
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 14)),
    );
  }

  Widget filterGrid(List<Widget> fields) =>
      LayoutBuilder(builder: (context, constraints) {
        const gap = 10.0;
        final columns = constraints.maxWidth >= 420 ? 2 : 1;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
            spacing: gap,
            runSpacing: 12,
            children: fields
                .map((field) => SizedBox(width: width, child: field))
                .toList());
      });
  Future<void> _loadSavedDiscoverPreferences({bool force = false}) async {
    if (_discoverPreferencesLoaded && !force) return;
    if (force) {
      for (final controller in [a, b, c, ...filters.values]) {
        controller.clear();
      }
      selectedFilterHobbyIds.clear();
      selectedFilterHabitIds.clear();
    }
    try {
      final results = await Future.wait([
        widget.api.get('/partner-preferences', authenticated: true),
        widget.api
            .get('/user-profile', authenticated: true)
            .catchError((_) => <String, dynamic>{'data': null}),
        widget.api
            .get('/public/discovery-settings')
            .catchError((_) => <String, dynamic>{'data': null}),
      ]);
      final pref = results[0]['data'],
          profile = results[1]['data'],
          discoverySettings = results[2]['data'];
      adminAgeGapEnabled = discoverySettings is Map
          ? discoverySettings['discoverAgeGapEnabled'] != false
          : true;
      final ownGender = profile is Map ? profile['gender']?.toString() : '';
      final opposite = ownGender == 'Male'
          ? 'Female'
          : ownGender == 'Female'
              ? 'Male'
              : '';
      final values =
          pref is Map ? Map<String, dynamic>.from(pref) : <String, dynamic>{};
      _discoverRowVersion = values['rowVersion']?.toString();
      _discoverAdditionalRequirements =
          values['additionalRequirements']?.toString();
      filters['preferredGender']!.text =
          values['preferredGender']?.toString() ?? opposite;
      filters['maritalStatus']!.text =
          values['maritalStatus']?.toString() ?? '';
      final age = values['age'];
      if (age is Map) {
        final min = (age['minAge'] as num?)?.toInt(),
            max = (age['maxAge'] as num?)?.toInt();
        if (!(min == 21 && max == 35)) {
          b.text = min?.toString() ?? '';
          c.text = max?.toString() ?? '';
        }
      }
      final height = values['height'];
      if (height is Map) {
        filters['minHeightFeet']!.text = height['minFeet']?.toString() ?? '';
        filters['minHeightInches']!.text =
            height['minInches']?.toString() ?? '';
        filters['maxHeightFeet']!.text = height['maxFeet']?.toString() ?? '';
        filters['maxHeightInches']!.text =
            height['maxInches']?.toString() ?? '';
      }
      final community = values['community'];
      if (community is Map) {
        for (final key in [
          'religionId',
          'casteId',
          'subCasteId',
          'motherTongue'
        ]) {
          filters[key]!.text = community[key]?.toString() ?? '';
        }
      }
      final career = values['career'];
      if (career is Map) {
        for (final key in [
          'educationFieldId',
          'courseId',
          'qualificationId',
          'occupationId',
          'professionId',
          'workType'
        ]) {
          filters[key]!.text = career[key]?.toString() ?? '';
        }
        // Stored/sent in rupees; displayed in LPA to match Web's "(LPA)" fields.
        for (final key in ['minYearlyIncome', 'maxYearlyIncome']) {
          final rupees = (career[key] as num?);
          filters[key]!.text =
              rupees == null ? '' : (rupees / 100000).toString();
        }
      }
      final location = values['location'];
      if (location is Map) {
        for (final key in ['countryId', 'stateId', 'cityId']) {
          filters[key]!.text = location[key]?.toString() ?? '';
        }
      }
      final lifestyle = values['lifestyle'];
      if (lifestyle is Map) {
        final hobbies = lifestyle['hobbyIds'];
        if (hobbies is List) {
          selectedFilterHobbyIds.clear();
          selectedFilterHobbyIds
              .addAll(hobbies.whereType<num>().map((x) => x.toInt()));
        }
        final habits = lifestyle['habitIds'];
        if (habits is List) {
          selectedFilterHabitIds.clear();
          selectedFilterHabitIds
              .addAll(habits.whereType<num>().map((x) => x.toInt()));
        }
      }
    } catch (_) {}
    _discoverPreferencesLoaded = true;
  }

  Future<void> _fetchDiscoverOptions(String key, String path,
      {bool showLoading = false}) async {
    final token = (_discoveryOptionTokens[key] ?? 0) + 1;
    _discoveryOptionTokens[key] = token;
    if (showLoading && mounted)
      setState(() => _loadingDiscoveryOptions.add(key));
    if (showLoading) _discoveryOptionErrors.remove(key);
    try {
      final r = await widget.api.get(path, authenticated: true);
      if (_discoveryOptionTokens[key] != token) return;
      final d = r['data'];
      discoveryOptions[key] = d is List
          ? d.whereType<Map>().map((raw) {
              final x = Map<String, dynamic>.from(raw);
              if (path.contains('/locations/countries'))
                return {'id': x['countryId'], 'name': x['countryName']};
              if (path.contains('/locations/states'))
                return {'id': x['stateId'], 'name': x['stateName']};
              if (path.contains('/locations/cities'))
                return {'id': x['cityId'], 'name': x['cityName']};
              return x;
            }).toList()
          : [];
      _discoveryOptionErrors.remove(key);
    } catch (error) {
      if (_discoveryOptionTokens[key] == token) {
        discoveryOptions[key] = [];
        _discoveryOptionErrors[key] =
            friendlyErrorMessage(error);
      }
    } finally {
      if (_discoveryOptionTokens[key] == token && mounted) {
        _loadingDiscoveryOptions.remove(key);
        if (showLoading) {
          setState(() {});
          _discoverModalSetState?.call(() {});
        }
      }
    }
  }

  Future<void> _loadDiscoveryOptions() async {
    for (final e in {
      'religionId': '/reference-data/religions',
      'motherTongue': '/reference-data/mother-tongues',
      'qualificationId': '/reference-data/qualifications',
      'occupationId': '/reference-data/occupations',
      'countryId': '/locations/countries',
      'hobbyIds': '/reference-data/hobbies',
      'habitIds': '/reference-data/habits'
    }.entries) {
      await _fetchDiscoverOptions(e.key, e.value);
    }
    final religion = int.tryParse(filters['religionId']!.text),
        caste = int.tryParse(filters['casteId']!.text),
        qualification = int.tryParse(filters['qualificationId']!.text),
        course = int.tryParse(filters['courseId']!.text),
        occupation = int.tryParse(filters['occupationId']!.text),
        country = int.tryParse(filters['countryId']!.text),
        state = int.tryParse(filters['stateId']!.text);
    if (religion != null)
      await _fetchDiscoverOptions(
          'casteId', '/reference-data/castes?religionId=$religion');
    if (caste != null)
      await _fetchDiscoverOptions(
          'subCasteId', '/reference-data/sub-castes?casteId=$caste');
    if (qualification != null)
      await _fetchDiscoverOptions(
          'courseId', '/reference-data/courses?qualificationId=$qualification');
    if (course != null)
      await _fetchDiscoverOptions('educationFieldId',
          '/reference-data/education-fields?courseId=$course');
    if (occupation != null)
      await _fetchDiscoverOptions('professionId',
          '/reference-data/professions?occupationId=$occupation');
    if (country != null)
      await _fetchDiscoverOptions(
          'stateId', '/locations/states?countryId=$country');
    if (state != null)
      await _fetchDiscoverOptions('cityId', '/locations/cities?stateId=$state');
  }

  Future<void> _changeDiscoverFilter(String key, String? value) async {
    const clear = {
      'religionId': ['casteId', 'subCasteId'],
      'casteId': ['subCasteId'],
      'qualificationId': ['courseId', 'educationFieldId'],
      'courseId': ['educationFieldId'],
      'occupationId': ['professionId'],
      'countryId': ['stateId', 'cityId'],
      'stateId': ['cityId']
    };
    const next = <String, String>{
      'religionId': 'casteId',
      'casteId': 'subCasteId',
      'qualificationId': 'courseId',
      'courseId': 'educationFieldId',
      'occupationId': 'professionId',
      'countryId': 'stateId',
      'stateId': 'cityId'
    };
    final child = next[key];
    setState(() {
      filters[key]!.text = value ?? '';
      for (final dependent in clear[key] ?? const <String>[]) {
        filters[dependent]!.clear();
        discoveryOptions[dependent] = [];
        _discoveryOptionErrors.remove(dependent);
        _loadingDiscoveryOptions.remove(dependent);
        _discoveryOptionTokens[dependent] =
            (_discoveryOptionTokens[dependent] ?? 0) + 1;
      }
      if (value != null && child != null) _loadingDiscoveryOptions.add(child);
    });
    _discoverModalSetState?.call(() {});
    final id = int.tryParse(value ?? '');
    if (child != null && id != null) {
      final route = switch (key) {
        'religionId' => '/reference-data/castes?religionId=$id',
        'casteId' => '/reference-data/sub-castes?casteId=$id',
        'qualificationId' => '/reference-data/courses?qualificationId=$id',
        'courseId' => '/reference-data/education-fields?courseId=$id',
        'occupationId' => '/reference-data/professions?occupationId=$id',
        'countryId' => '/locations/states?countryId=$id',
        _ => '/locations/cities?stateId=$id'
      };
      await _fetchDiscoverOptions(child, route, showLoading: true);
    }
  }

  String? validateDiscoverFilters() {
    final minAge = b.text.trim().isEmpty ? null : int.tryParse(b.text.trim());
    final maxAge = c.text.trim().isEmpty ? null : int.tryParse(c.text.trim());
    if (b.text.trim().isNotEmpty && minAge == null ||
        c.text.trim().isNotEmpty && maxAge == null)
      return 'Enter valid minimum and maximum ages.';
    if ((minAge != null && minAge < 18) || (maxAge != null && maxAge < 18))
      return 'Age must be 18 or above.';
    if (minAge != null && maxAge != null && minAge > maxAge)
      return 'Minimum age cannot exceed maximum age.';
    final minIncome = filters['minYearlyIncome']!.text.trim().isEmpty
        ? null
        : num.tryParse(filters['minYearlyIncome']!.text.trim());
    final maxIncome = filters['maxYearlyIncome']!.text.trim().isEmpty
        ? null
        : num.tryParse(filters['maxYearlyIncome']!.text.trim());
    if (filters['minYearlyIncome']!.text.trim().isNotEmpty &&
            minIncome == null ||
        filters['maxYearlyIncome']!.text.trim().isNotEmpty && maxIncome == null)
      return 'Enter valid yearly income values.';
    if (minIncome != null && maxIncome != null && minIncome > maxIncome)
      return 'Minimum income cannot exceed maximum income.';
    int? feet(String key) => filters[key]!.text.trim().isEmpty
        ? null
        : int.tryParse(filters[key]!.text.trim());
    int? inches(String key) => filters[key]!.text.trim().isEmpty
        ? null
        : int.tryParse(filters[key]!.text.trim());
    for (final key in ['minHeightFeet', 'maxHeightFeet']) {
      final value = feet(key);
      if (filters[key]!.text.trim().isNotEmpty &&
          (value == null || value < 4 || value > 7))
        return 'Height in feet must be between 4 and 7.';
    }
    for (final key in ['minHeightInches', 'maxHeightInches']) {
      final value = inches(key);
      if (filters[key]!.text.trim().isNotEmpty &&
          (value == null || value < 0 || value > 11))
        return 'Height inches must be between 0 and 11.';
    }
    final minTotal = feet('minHeightFeet') == null
        ? null
        : feet('minHeightFeet')! * 12 + (inches('minHeightInches') ?? 0);
    final maxTotal = feet('maxHeightFeet') == null
        ? null
        : feet('maxHeightFeet')! * 12 + (inches('maxHeightInches') ?? 0);
    if (minTotal != null && maxTotal != null && minTotal > maxTotal)
      return 'Minimum height cannot exceed maximum height.';
    return null;
  }

  Map<String, dynamic> _buildDiscoverPreferencesPayload(
      {bool cleared = false}) {
    if (cleared) {
      return {
        'preferredGender': filters['preferredGender']!.text.trim().isEmpty
            ? null
            : filters['preferredGender']!.text.trim(),
        'maritalStatus': null,
        'additionalRequirements': _discoverAdditionalRequirements,
        'rowVersion': _discoverRowVersion,
        'age': null,
        'height': null,
        'community': null,
        'career': null,
        'location': null,
        'lifestyle': null,
      };
    }
    int? i(String key) => int.tryParse(filters[key]!.text.trim());
    String? s(String key) =>
        filters[key]!.text.trim().isEmpty ? null : filters[key]!.text.trim();
    final minAge = int.tryParse(b.text.trim()),
        maxAge = int.tryParse(c.text.trim());
    final minIncomeLpa = num.tryParse(filters['minYearlyIncome']!.text.trim()),
        maxIncomeLpa = num.tryParse(filters['maxYearlyIncome']!.text.trim());
    return {
      'preferredGender': s('preferredGender'),
      'maritalStatus': s('maritalStatus'),
      'additionalRequirements': _discoverAdditionalRequirements,
      'rowVersion': _discoverRowVersion,
      'age': adminAgeGapEnabled ? null : {'minAge': minAge, 'maxAge': maxAge},
      'height': {
        'minFeet': i('minHeightFeet'),
        'minInches': i('minHeightInches'),
        'maxFeet': i('maxHeightFeet'),
        'maxInches': i('maxHeightInches')
      },
      'community': {
        'religionId': i('religionId'),
        'casteId': i('casteId'),
        'subCasteId': i('subCasteId'),
        'motherTongue': s('motherTongue')
      },
      'career': {
        'educationFieldId': i('educationFieldId'),
        'courseId': i('courseId'),
        'qualificationId': i('qualificationId'),
        'occupationId': i('occupationId'),
        'professionId': i('professionId'),
        'workType': s('workType'),
        'minYearlyIncome':
            minIncomeLpa == null ? null : (minIncomeLpa * 100000).round(),
        'maxYearlyIncome':
            maxIncomeLpa == null ? null : (maxIncomeLpa * 100000).round()
      },
      'location': {
        'countryId': i('countryId'),
        'stateId': i('stateId'),
        'cityId': i('cityId')
      },
      'lifestyle': {
        'hobbyIds': selectedFilterHobbyIds.toList(),
        'habitIds': selectedFilterHabitIds.toList()
      },
    };
  }

  // Mirrors PartnerPreferencesPage.tsx's runSearch(), which always persists
  // the form to /partner-preferences before querying discover results. Without
  // this, filters changed on mobile only ever affected this device's local
  // results and never reached Web or any other signed-in device.
  Future<bool> _saveDiscoverPreferences({bool cleared = false}) async {
    try {
      final r = await widget.api.put('/partner-preferences',
          body: _buildDiscoverPreferencesPayload(cleared: cleared),
          authenticated: true);
      final saved = r['data'];
      _discoverRowVersion =
          saved is Map ? saved['rowVersion']?.toString() : _discoverRowVersion;
      return true;
    } on ApiException catch (e) {
      if (e.statusCode == 409) {
        // Another device/platform saved first - reload its snapshot rather
        // than retrying a stale rowVersion and silently overwriting it.
        await _loadSavedDiscoverPreferences(force: true);
        if (mounted)
          setState(() => filterValidationError =
              'Your filters were updated on another device. The latest saved filters have been loaded; your conflicting changes were not saved.');
        return false;
      }
      rethrow;
    }
  }

  Future<void> clearDiscoverFilters() async {
    for (final controller in [a, b, c, ...filters.values]) {
      controller.clear();
    }
    selectedFilterHobbyIds.clear();
    selectedFilterHabitIds.clear();
    filterValidationError = null;
    discoverPage = 1;
    items = [];
    await _saveDiscoverPreferences(cleared: true);
    await load();
  }

  // preferredGender is excluded, same as _discoverFiltersAreDefault() above -
  // it's always auto-filled with the opposite gender, never a filter the
  // member actually chose, so it must not inflate this count.
  int get activeDiscoverFilterCount =>
      [
        a,
        b,
        c,
        ...filters.entries
            .where((e) => e.key != 'preferredGender')
            .map((e) => e.value)
      ].where((x) => x.text.trim().isNotEmpty).length +
      (selectedFilterHobbyIds.isNotEmpty ? 1 : 0) +
      (selectedFilterHabitIds.isNotEmpty ? 1 : 0);
  Future<void> openDiscoverFilters() async {
    filterValidationError = null;
    await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: AppPalette.background,
        builder: (ctx) => StatefulBuilder(builder: (ctx, setModalState) {
              _discoverModalSetState = setModalState;
              final keyboardInset = MediaQuery.viewInsetsOf(ctx).bottom;
              final screenHeight = MediaQuery.sizeOf(ctx).height;
              final sheetHeight = (screenHeight - keyboardInset - 32)
                  .clamp(300.0, screenHeight * .88)
                  .toDouble();
              return Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, keyboardInset + 16),
                  child: SizedBox(
                      height: sheetHeight,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              const Expanded(
                                  child: Text('Filter matches',
                                      style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w700,
                                          color: AppPalette.darkMaroon))),
                              IconButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  icon: const Icon(Icons.close,
                                      color: AppPalette.darkMaroon))
                            ]),
                            Expanded(
                                child: SingleChildScrollView(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                  // No free-text name/keyword search on Web's PartnerPreferencesPage -
                                  // every filter there is a structured field, so this one was extra.
                                  // Web only shows the age filter when the admin has turned the
                                  // global age-gap matching OFF (PartnerPreferencesPage.tsx's
                                  // `{!adminAgeGapEnabled && <FilterSection title="Age">...}`) -
                                  // otherwise age is matched automatically and isn't user-editable.
                                  if (!adminAgeGapEnabled)
                                    Row(children: [
                                      Expanded(
                                          child: field('Minimum age', b,
                                              keyboard: TextInputType.number)),
                                      const SizedBox(width: 8),
                                      Expanded(
                                          child: field('Maximum age', c,
                                              keyboard: TextInputType.number))
                                    ])
                                  else
                                    const Padding(
                                        padding: EdgeInsets.only(bottom: 10),
                                        child: Text(
                                            'Age is matched automatically for all members.',
                                            style: TextStyle(
                                                color: AppPalette.secondary,
                                                fontSize: 11,
                                                fontStyle: FontStyle.italic))),
                                  const Text('Religion & community',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: AppPalette.maroon)),
                                  filterGrid([
                                    filterField('Religion', 'religionId'),
                                    filterField('Caste', 'casteId'),
                                    filterField('Sub-caste', 'subCasteId'),
                                    filterField('Mother tongue', 'motherTongue')
                                  ]),
                                  const SizedBox(height: 10),
                                  const Text('Personal preferences',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: AppPalette.maroon)),
                                  // No "Preferred gender" filter either - Web never exposes it as an
                                  // editable filter control; it's fixed from the user's own profile.
                                  filterGrid([
                                    filterField(
                                        'Marital status', 'maritalStatus'),
                                    filterField(
                                        'Min height feet', 'minHeightFeet',
                                        numeric: true),
                                    filterField(
                                        'Min height inches', 'minHeightInches',
                                        numeric: true),
                                    filterField(
                                        'Max height feet', 'maxHeightFeet',
                                        numeric: true),
                                    filterField(
                                        'Max height inches', 'maxHeightInches',
                                        numeric: true)
                                  ]),
                                  const SizedBox(height: 10),
                                  const Text('Education & career',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: AppPalette.maroon)),
                                  // Mirrors PartnerPreferencesPage.tsx's 5 career selects exactly -
                                  // education/profession/workType are write-only strings Web derives
                                  // from these same selections, never separate filter inputs.
                                  filterGrid([
                                    filterField(
                                        'Education level', 'qualificationId'),
                                    filterField('Course / degree', 'courseId'),
                                    filterField(
                                        'Specialization', 'educationFieldId'),
                                    filterField('Occupation', 'professionId'),
                                    filterField('Work type', 'occupationId'),
                                    filterField('Min yearly income (LPA)',
                                        'minYearlyIncome',
                                        numeric: true),
                                    filterField('Max yearly income (LPA)',
                                        'maxYearlyIncome',
                                        numeric: true)
                                  ]),
                                  TextButton.icon(
                                      onPressed: () async {
                                        await _loadSavedDiscoverPreferences(
                                            force: true);
                                        setModalState(() {});
                                      },
                                      icon: const Icon(Icons.refresh,
                                          color: Color(0xFFB68A55)),
                                      label:
                                          const Text('Use saved preferences')),
                                  const SizedBox(height: 10),
                                  const Text('Location',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: AppPalette.maroon)),
                                  filterGrid([
                                    filterField('Country', 'countryId'),
                                    filterField('State', 'stateId'),
                                    filterField('City', 'cityId')
                                  ]),
                                  const SizedBox(height: 10),
                                  const Text('Hobbies & habits',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: AppPalette.maroon)),
                                  lifestyleChips(
                                      'Hobbies',
                                      discoveryOptions['hobbyIds'] ?? const [],
                                      selectedFilterHobbyIds,
                                      loading: _loadingDiscoveryOptions
                                          .contains('hobbyIds')),
                                  lifestyleChips(
                                      'Habits',
                                      discoveryOptions['habitIds'] ?? const [],
                                      selectedFilterHabitIds,
                                      loading: _loadingDiscoveryOptions
                                          .contains('habitIds')),
                                ]))),
                            if (filterValidationError != null)
                              Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Text(filterValidationError!,
                                      style: const TextStyle(
                                          color: AppPalette.error))),
                            Row(children: [
                              Expanded(
                                  child: OutlinedButton(
                                      onPressed: () {
                                        Navigator.pop(ctx);
                                        clearDiscoverFilters();
                                      },
                                      child: const Text('Clear all'))),
                              const SizedBox(width: 10),
                              Expanded(
                                  child: FilledButton(
                                      onPressed: () async {
                                        final issue = validateDiscoverFilters();
                                        if (issue != null) {
                                          setModalState(() =>
                                              filterValidationError = issue);
                                          return;
                                        }
                                        Navigator.pop(ctx);
                                        discoverPage = 1;
                                        await _saveDiscoverPreferences();
                                        await load();
                                      },
                                      child: const Text('Apply filters'))),
                            ]),
                          ])));
            }));
    _discoverModalSetState = null;
  }

  List<Widget> discover() => [
        const UserSectionHeader(
            title: 'Find your match',
            subtitle: 'Discover profiles aligned with your preferences.'),
        panel(LayoutBuilder(builder: (context, constraints) {
          final filterButton = OutlinedButton.icon(
            onPressed: working ? null : openDiscoverFilters,
            icon: const Icon(Icons.tune_rounded, size: 16),
            label: Text(activeDiscoverFilterCount == 0
                ? 'Refine search'
                : 'Filters ($activeDiscoverFilterCount)'),
          );
          if (constraints.maxWidth < 350)
            return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Explore compatible profiles',
                      style:
                          TextStyle(color: AppPalette.secondary, fontSize: 12)),
                  const SizedBox(height: 10),
                  filterButton,
                ]);
          return Row(children: [
            const Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text('Your discovery list',
                      style: TextStyle(
                          color: AppPalette.darkMaroon,
                          fontSize: 14,
                          fontWeight: FontWeight.w700)),
                  SizedBox(height: 3),
                  Text('Refine by community, lifestyle and location.',
                      style:
                          TextStyle(color: AppPalette.secondary, fontSize: 10)),
                ])),
            const SizedBox(width: 8),
            filterButton,
          ]);
        })),
        // Matches DiscoverPage.tsx's idle PageState ("Set your preferences") -
        // no suggestions are shown until the member actually applies a filter.
        if (discoverIdle)
          UserEmptyState(
            icon: Icons.tune_rounded,
            title: 'Set your preferences',
            message:
                'Use the filters above to find profiles that match what you\'re looking for.',
            action: OutlinedButton.icon(
                onPressed: working ? null : openDiscoverFilters,
                icon: const Icon(Icons.tune_rounded, size: 16),
                label: const Text('Open filters')),
          )
        else if (items.isEmpty)
          UserEmptyState(
            icon: Icons.search_off_rounded,
            title: 'No profiles found',
            message: 'Try adjusting or clearing your filters.',
            action: OutlinedButton.icon(
                onPressed: working ? null : openDiscoverFilters,
                icon: const Icon(Icons.tune_rounded, size: 16),
                label: const Text('Adjust filters')),
          ),
        // Matches PartnerPreferencesPage.tsx's results heading exactly ("X profiles"),
        // the live /preferences page — not the unused DiscoverPage.tsx, whose
        // "X verified profiles found" copy doesn't actually ship.
        if (items.isNotEmpty)
          Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                  '$totalCount ${totalCount == 1 ? 'profile' : 'profiles'} · verified by VedicVivah',
                  style: const TextStyle(
                      color: AppPalette.secondary, fontSize: 12))),
        if (totalPages > 1)
          Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    OutlinedButton(
                        onPressed: working || discoverPage <= 1
                            ? null
                            : () {
                                discoverPage--;
                                load();
                              },
                        child: const Text('Previous')),
                    Text('Page $discoverPage of $totalPages',
                        style: const TextStyle(color: AppPalette.secondary)),
                    FilledButton(
                        onPressed: working || discoverPage >= totalPages
                            ? null
                            : () {
                                discoverPage++;
                                load();
                              },
                        child: const Text('Next')),
                  ])),
        ...items.asMap().entries.expand((entry) {
          final p = entry.value;
          final id = (p['userId'] ?? p['id'] ?? '').toString();
          final name = ('' +
                  (p['firstName'] ?? '').toString() +
                  ' ' +
                  (p['lastName'] ?? '').toString())
              .trim();
          final details = [
            p['profession'],
            p['education'],
            p['religionName'],
            p['casteName']
          ].where((x) => x != null && x.toString().isNotEmpty).join(' · ');
          final status = interestStatuses[id] ?? '';
          final avatar = discoveryAvatars[id];
          final shortlisted = shortlistedIds.contains(id);
          final adsHere = (discoverAdSlotMap[entry.key] ?? const <int>[])
              .map((i) => discoverAds[i])
              .toList();
          int? profileAge;
          final dob = DateTime.tryParse(p['dateOfBirth']?.toString() ?? '');
          if (dob != null) {
            final now = DateTime.now();
            profileAge = now.year - dob.year;
            if (now.month < dob.month ||
                (now.month == dob.month && now.day < dob.day)) profileAge--;
          }
          final ageValue = p['age'] ?? profileAge;
          final heightValue = p['heightFeet'] != null
              ? '${p['heightFeet']}′${p['heightInches'] ?? 0}″'
              : null;
          final locationValue = [p['cityName'], p['stateName']]
              .where((x) => x != null && x.toString().trim().isNotEmpty)
              .join(', ');
          Widget detailItem(IconData icon, String value) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                  color: AppPalette.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: AppPalette.border.withValues(alpha: .75))),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: 14, color: AppPalette.gold),
                const SizedBox(width: 6),
                Flexible(
                    child: Text(value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppPalette.darkMaroon))),
              ]),
            );
          }

          final profileCard = AdminFadeIn(
            key: ValueKey(id),
            delay: Duration(milliseconds: 25 * entry.key),
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: AppPalette.surface,
                borderRadius: BorderRadius.circular(20),
                border:
                    Border.all(color: AppPalette.border.withValues(alpha: .9)),
                boxShadow: [
                  BoxShadow(
                      color: AppPalette.darkMaroon.withValues(alpha: .055),
                      blurRadius: 18,
                      offset: const Offset(0, 7))
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 196,
                      width: double.infinity,
                      child: Stack(fit: StackFit.expand, children: [
                        ColoredBox(
                          color: AppPalette.background,
                          child: avatar == null
                              ? Center(
                                  child: Container(
                                  width: 76,
                                  height: 76,
                                  decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: const LinearGradient(colors: [
                                        AppPalette.champagne,
                                        AppPalette.background
                                      ]),
                                      border: Border.all(
                                          color: AppPalette.gold
                                              .withValues(alpha: .45))),
                                  alignment: Alignment.center,
                                  child: Text(
                                      name.isEmpty
                                          ? 'V'
                                          : name[0].toUpperCase(),
                                      style: const TextStyle(
                                          color: AppPalette.maroon,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 30)),
                                ))
                              : Image.memory(avatar,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stack) =>
                                      Center(
                                          child: Icon(
                                              Icons.person_outline_rounded,
                                              size: 58,
                                              color: AppPalette.gold
                                                  .withValues(alpha: .8)))),
                        ),
                        Positioned(
                          left: 12,
                          top: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                                color:
                                    AppPalette.surface.withValues(alpha: .96),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                    color: const Color(0xFF287A55)
                                        .withValues(alpha: .35))),
                            child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.verified_rounded,
                                      size: 14, color: Color(0xFF287A55)),
                                  SizedBox(width: 5),
                                  Text('VERIFIED',
                                      style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: .7,
                                          color: Color(0xFF287A55))),
                                ]),
                          ),
                        ),
                        if (status.isNotEmpty)
                          Positioned(
                            right: 12,
                            top: 12,
                            child: UserStatusPill(
                                label: status.toUpperCase(),
                                color: status == 'Accepted'
                                    ? const Color(0xFF287A55)
                                    : AppPalette.gold),
                          ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          height: 66,
                          child: DecoratedBox(
                              decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                Colors.transparent,
                                Colors.black.withValues(alpha: .48)
                              ]))),
                        ),
                        Positioned(
                          left: 14,
                          right: 14,
                          bottom: 12,
                          child: Text(name.isEmpty ? 'VedicVivah member' : name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: .1,
                                  shadows: [
                                    Shadow(
                                        color: Colors.black45,
                                        blurRadius: 8,
                                        offset: Offset(0, 1))
                                  ])),
                        ),
                      ]),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(spacing: 7, runSpacing: 7, children: [
                              if (ageValue != null &&
                                  ageValue.toString().trim().isNotEmpty)
                                detailItem(
                                    Icons.cake_outlined, '$ageValue yrs'),
                              if (heightValue != null)
                                detailItem(Icons.height_rounded, heightValue),
                              if (locationValue.isNotEmpty)
                                detailItem(
                                    Icons.location_on_outlined, locationValue),
                            ]),
                            if (details.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Icon(Icons.work_outline_rounded,
                                          size: 16, color: AppPalette.gold),
                                      const SizedBox(width: 8),
                                      Expanded(
                                          child: Text(details,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  color: AppPalette.secondary,
                                                  fontSize: 12,
                                                  height: 1.4))),
                                    ]),
                              ),
                            if ((p['aboutMe'] ?? '')
                                .toString()
                                .trim()
                                .isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 9),
                                child: Text(p['aboutMe'].toString(),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: AppPalette.secondary,
                                        fontSize: 12,
                                        height: 1.45)),
                              ),
                            const SizedBox(height: 13),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: working || id.isEmpty
                                    ? null
                                    : () => _viewProfile(id),
                                icon: const Icon(Icons.person_search_rounded,
                                    size: 17),
                                label: const Text('View full profile'),
                                style: OutlinedButton.styleFrom(
                                    foregroundColor: AppPalette.maroon,
                                    side: BorderSide(
                                        color: AppPalette.gold
                                            .withValues(alpha: .65)),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(12))),
                              ),
                            ),
                            const SizedBox(height: 9),
                            Row(children: [
                              Expanded(
                                  child: OutlinedButton.icon(
                                onPressed:
                                    id.isEmpty || _pendingInterest.contains(id)
                                        ? null
                                        : () => _toggleShortlist(id),
                                icon: _pendingInterest.contains(id)
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppPalette.maroon))
                                    : Icon(
                                        shortlisted
                                            ? Icons.bookmark_added_rounded
                                            : Icons.bookmark_add_outlined,
                                        size: 16,
                                        color: AppPalette.maroon),
                                label: Text(
                                    shortlisted ? 'Shortlisted' : 'Shortlist',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis),
                                style: OutlinedButton.styleFrom(
                                    foregroundColor: AppPalette.maroon,
                                    side: const BorderSide(
                                        color: AppPalette.border),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 11),
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(12))),
                              )),
                              const SizedBox(width: 9),
                              Expanded(
                                  child: _interestButton(id, name, status)),
                            ]),
                            if (status == 'Accepted')
                              Padding(
                                  padding: const EdgeInsets.only(top: 9),
                                  child: SizedBox(
                                      width: double.infinity,
                                      child: OutlinedButton.icon(
                                        onPressed: id.isEmpty ||
                                                _pendingInterest.contains(id)
                                            ? null
                                            : () => _messageUser(id),
                                        icon: const Icon(
                                            Icons.chat_bubble_outline_rounded,
                                            size: 16),
                                        label: const Text('Message'),
                                        style: OutlinedButton.styleFrom(
                                            foregroundColor:
                                                const Color(0xFF2E6F9E),
                                            side: const BorderSide(
                                                color: Color(0xFF2E6F9E)),
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 11),
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12))),
                                      ))),
                            const Divider(height: 22, color: AppPalette.border),
                            Row(children: [
                              TextButton.icon(
                                  onPressed: working || id.isEmpty
                                      ? null
                                      : () => _report(id),
                                  icon:
                                      const Icon(Icons.flag_outlined, size: 14),
                                  label: const Text('Report'),
                                  style: TextButton.styleFrom(
                                      foregroundColor: AppPalette.secondary,
                                      visualDensity: VisualDensity.compact)),
                              const Spacer(),
                              TextButton.icon(
                                  onPressed: working || id.isEmpty
                                      ? null
                                      : () => _block(id),
                                  icon: const Icon(Icons.block_outlined,
                                      size: 14),
                                  label: const Text('Block'),
                                  style: TextButton.styleFrom(
                                      foregroundColor: AppPalette.error,
                                      visualDensity: VisualDensity.compact)),
                            ]),
                          ]),
                    ),
                  ]),
            ),
          );
          if (adsHere.isEmpty) return [profileCard];
          Widget adPanel(int adIdx, Map<String, dynamic> ad) {
            final companyName = (ad['companyName'] ?? 'Sponsored').toString();
            final campaignId = (ad['campaignId'] ?? '').toString();
            final videoUrl = ad['videoUrl']?.toString();
            final preferVideo = ad['preferVideo'] == true;
            final slotKey = '${entry.key}-$adIdx|$campaignId';
            final cardKey =
                _adCardKeys.putIfAbsent(slotKey, GlobalKey<_AdCardState>.new);
            return panel(_AdCard(
                key: cardKey,
                companyName: companyName,
                photoBytes: discoverAdPhotos[campaignId],
                videoPath: videoUrl,
                preferVideo: preferVideo));
          }

          return [
            profileCard,
            ...adsHere.asMap().entries.map((e) => adPanel(e.key, e.value))
          ];
        }),
      ];
  // Mirrors DiscoverPage.tsx's view-profile modal design exactly: a centred
  // avatar (gated on interestAccepted, same as Web), a VERIFIED badge, name +
  // gender/age subtitle, then grouped sections (Personal, Contact, Physical,
  // Religion & Community, Education & Career, Family, Location & Residence,
  // About) - each shown only when it has at least one non-empty field, same
  // as Web's conditional section rendering.
  Future<void> _viewProfile(String userId) async {
    try {
      setState(() => working = true);
      final response =
          await widget.api.get('/user-profile/$userId', authenticated: true);
      final p = response['data'] is Map
          ? Map<String, dynamic>.from(response['data'])
          : <String, dynamic>{};
      var accepted = false;
      try {
        final status = await widget.api
            .get('/interests/status/$userId', authenticated: true);
        accepted = status['data']?.toString() == 'Accepted';
      } catch (_) {}
      if (!mounted) return;
      String? s(dynamic v) =>
          v == null || v.toString().trim().isEmpty ? null : v.toString();
      final dob = DateTime.tryParse(p['dateOfBirth']?.toString() ?? '');
      int? age;
      if (dob != null) {
        final now = DateTime.now();
        age = now.year - dob.year;
        if (now.month < dob.month ||
            (now.month == dob.month && now.day < dob.day)) age = age - 1;
      }
      final firstName = s(p['firstName']) ?? 'VedicVivah';
      final lastName = s(p['lastName']) ?? 'member';
      final name = '$firstName $lastName';
      final initials = ((firstName.isNotEmpty ? firstName[0] : '') +
              (lastName.isNotEmpty ? lastName[0] : ''))
          .toUpperCase();
      final avatarBytes = accepted ? discoveryAvatars[userId] : null;
      final heightStr = p['heightFeet'] != null
          ? '${p['heightFeet']}′${p['heightInches'] ?? 0}″'
          : null;
      final incomeStr = p['yearlyIncome'] != null
          ? '₹${((p['yearlyIncome'] as num) / 100000).toStringAsFixed(2)} LPA'
          : null;
      final personal = <(String, String)>[
        if (age != null) ('Age', '$age yrs'),
        if (s(p['gender']) != null) ('Gender', s(p['gender'])!),
        if (s(p['dateOfBirth']) != null)
          ('Date of birth', s(p['dateOfBirth'])!.split('T').first),
        if (s(p['timeOfBirth']) != null)
          ('Time of birth', s(p['timeOfBirth'])!),
        if (s(p['birthPlace']) != null) ('Birth place', s(p['birthPlace'])!),
        if (p['disabilityStatus'] == true) ('Disability', 'Yes'),
        if (p['disabilityStatus'] == true && s(p['disabilityDetails']) != null)
          ('Disability details', s(p['disabilityDetails'])!),
      ];
      final physical = <(String, String)>[
        if (heightStr != null) ('Height', heightStr),
        if (p['weight'] != null) ('Weight', '${p['weight']} kg'),
      ];
      final religion = <(String, String)>[
        if (s(p['religionName']) != null) ('Religion', s(p['religionName'])!),
        if (s(p['casteName']) != null) ('Caste', s(p['casteName'])!),
        if (s(p['subCasteName']) != null) ('Sub-caste', s(p['subCasteName'])!),
        if (s(p['community']) != null) ('Community', s(p['community'])!),
        if (s(p['motherTongue']) != null)
          ('Mother tongue', s(p['motherTongue'])!),
      ];
      final career = <(String, String)>[
        if (s(p['education']) != null) ('Education', s(p['education'])!),
        if (s(p['qualification']) != null)
          ('Qualification', s(p['qualification'])!),
        if (s(p['course']) != null) ('Course', s(p['course'])!),
        if (s(p['profession']) != null) ('Occupation', s(p['profession'])!),
        if (s(p['workType']) != null) ('Work type', s(p['workType'])!),
        if (incomeStr != null) ('Yearly income', incomeStr),
      ];
      final family = <(String, String)>[
        if (s(p['fatherName']) != null) ('Father\'s name', s(p['fatherName'])!),
        if (s(p['motherName']) != null) ('Mother\'s name', s(p['motherName'])!),
        if (s(p['brother']) != null) ('Brother', s(p['brother'])!),
        if (s(p['sister']) != null) ('Sister', s(p['sister'])!),
        if (s(p['marriedBrotherCount']) != null)
          ('Married brothers', s(p['marriedBrotherCount'])!),
        if (s(p['marriedSisterCount']) != null)
          ('Married sisters', s(p['marriedSisterCount'])!),
        if (s(p['nanajiName']) != null) ('Nanaji name', s(p['nanajiName'])!),
        if (s(p['mosalSurname']) != null)
          ('Mosal surname', s(p['mosalSurname'])!),
        if (s(p['maritalStatus']) != null)
          ('Marital status', s(p['maritalStatus'])!),
      ];
      final location = <(String, String)>[
        if (s(p['countryName']) != null) ('Country', s(p['countryName'])!),
        if (s(p['stateName']) != null) ('State', s(p['stateName'])!),
        if (s(p['cityName']) != null) ('City', s(p['cityName'])!),
        if (s(p['pinCode']) != null) ('PIN code', s(p['pinCode'])!),
        if (s(p['nativePlace']) != null) ('Native place', s(p['nativePlace'])!),
        if (s(p['area']) != null) ('Area', s(p['area'])!),
        if (s(p['residenceType']) != null)
          ('Residence type', s(p['residenceType'])!),
        if (s(p['areaInSqFt']) != null) ('Area (sq.ft.)', s(p['areaInSqFt'])!),
        if (s(p['roomCount']) != null) ('Room count', s(p['roomCount'])!),
      ];
      final about = s(p['aboutMe']);
      final contactNumber = s(p['contactNumber']);
      Widget sectionHeader(String title) => Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 6),
          child: Text(title,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppPalette.maroon,
                  letterSpacing: .4)));
      Widget row(String label, String value, {bool locked = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
                width: 132,
                child: Text(label,
                    style: const TextStyle(
                        color: AppPalette.secondary, fontSize: 12))),
            Expanded(
                child: Text(value,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: locked
                            ? AppPalette.secondary
                            : AppPalette.darkMaroon,
                        fontStyle:
                            locked ? FontStyle.italic : FontStyle.normal))),
          ]));
      Widget section(String title, List<(String, String)> fields) {
        if (fields.isEmpty) return const SizedBox.shrink();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          sectionHeader(title),
          ...fields.map((e) => row(e.$1, e.$2))
        ]);
      }

      if (!mounted) return;
      await showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: AppPalette.background,
          builder: (ctx) => SafeArea(
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                  child: SizedBox(
                      height: MediaQuery.of(ctx).size.height * .88,
                      child: Column(children: [
                        Row(children: [
                          const Spacer(),
                          IconButton(
                              tooltip: 'Close profile details',
                              onPressed: () => Navigator.pop(ctx),
                              icon: const Icon(Icons.close,
                                  color: AppPalette.darkMaroon))
                        ]),
                        Container(
                          width: 84,
                          height: 84,
                          decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppPalette.champagne,
                              border: Border.all(
                                  color: AppPalette.border, width: 2)),
                          clipBehavior: Clip.antiAlias,
                          child: avatarBytes != null
                              ? Image.memory(avatarBytes, fit: BoxFit.cover)
                              : Center(
                                  child: Text(initials.isEmpty ? 'V' : initials,
                                      style: const TextStyle(
                                          fontSize: 27,
                                          fontWeight: FontWeight.w700,
                                          color: AppPalette.maroon))),
                        ),
                        if (!accepted)
                          const Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: Text(
                                  'Photos visible after interest is accepted',
                                  style: TextStyle(
                                      color: AppPalette.secondary,
                                      fontSize: 11,
                                      fontStyle: FontStyle.italic),
                                  textAlign: TextAlign.center)),
                        const SizedBox(height: 10),
                        const UserStatusPill(
                            label: 'VERIFIED', color: Color(0xFF287A55)),
                        const SizedBox(height: 8),
                        Text(name,
                            style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: AppPalette.darkMaroon)),
                        Text(
                            [s(p['gender']), age != null ? '$age yrs' : null]
                                .where((x) => x != null)
                                .join(' · '),
                            style: const TextStyle(
                                color: AppPalette.secondary, fontSize: 12)),
                        Expanded(
                            child: SingleChildScrollView(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                              section('Personal', personal),
                              sectionHeader('Contact'),
                              row(
                                  'Contact number',
                                  contactNumber ??
                                      'Visible after interest is accepted',
                                  locked: contactNumber == null),
                              section('Physical', physical),
                              section('Religion & community', religion),
                              section('Education & career', career),
                              section('Family', family),
                              section('Location & residence', location),
                              if (about != null) ...[
                                sectionHeader('About'),
                                Text(about,
                                    style: const TextStyle(
                                        fontSize: 13,
                                        color: AppPalette.darkMaroon,
                                        height: 1.4))
                              ],
                              const SizedBox(height: 10),
                            ]))),
                        SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('Close'))),
                      ])))));
    } catch (e) {
      if (mounted)
        setState(() => error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> _toggleShortlist(String userId) async {
    // Per-card pending state, not the screen-wide `working` flag - shortlisting
    // one card must not show a loading/disabled reaction on every other card.
    setState(() => _pendingInterest.add(userId));
    try {
      if (shortlistedIds.contains(userId)) {
        await widget.api.delete('/shortlists/$userId', authenticated: true);
        setState(() => shortlistedIds.remove(userId));
        if (mounted) showTopToast(context, 'Profile removed from shortlist.');
      } else {
        await widget.api
            .post('/shortlists/$userId', body: {}, authenticated: true);
        setState(() => shortlistedIds.add(userId));
        if (mounted) showTopToast(context, 'Profile added to shortlist.');
      }
    } catch (e) {
      if (mounted)
        showTopToast(context, friendlyErrorMessage(e),
            success: false);
    } finally {
      if (mounted) setState(() => _pendingInterest.remove(userId));
    }
  }

  Future<void> _messageUser(String userId) async {
    setState(() => _pendingInterest.add(userId));
    try {
      await widget.api
          .post('/conversations/$userId', body: {}, authenticated: true);
      widget.onOpenMessages?.call();
    } catch (e) {
      if (mounted)
        showTopToast(context, friendlyErrorMessage(e),
            success: false);
    } finally {
      if (mounted) setState(() => _pendingInterest.remove(userId));
    }
  }

  // Mirrors Web: a sent-but-unanswered interest can be withdrawn right from
  // the card; an accepted one shows as "Connected" and stays disabled.
  Widget _interestButton(String id, String name, String status) {
    final isPending = _pendingInterest.contains(id);
    final sending = isPending && status != 'Pending';
    final withdrawing = isPending && status == 'Pending';
    // Mirrors Web: once a Rejected row exists, re-sending from here would be
    // silently ignored by the backend (any non-Withdrawn row blocks a new
    // Send) — Rejected can only be revived via the Interests screen's
    // Resubmit action, so the button is disabled here too.
    final disabled = working ||
        id.isEmpty ||
        isPending ||
        status == 'Accepted' ||
        status == 'Rejected';
    final onTap = disabled
        ? null
        : (status == 'Pending'
            ? () => _withdrawInterest(id, name)
            : () => _sendInterest(id, name));
    final label = sending
        ? 'Sending...'
        : withdrawing
            ? 'Withdrawing...'
            : status == 'Accepted'
                ? 'Connected'
                : status == 'Pending'
                    ? 'Withdraw interest'
                    : status == 'Rejected'
                        ? 'Rejected'
                        : 'Send interest';
    final icon =
        status == 'Pending' ? Icons.undo_rounded : Icons.favorite_rounded;
    return FilledButton.icon(
      onPressed: onTap,
      icon: isPending
          ? const SizedBox(
              width: 15,
              height: 15,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: AppPalette.surface))
          : Icon(icon, size: 15),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: FilledButton.styleFrom(
          backgroundColor:
              status == 'Pending' ? AppPalette.secondary : AppPalette.maroon,
          foregroundColor: AppPalette.surface,
          disabledBackgroundColor: AppPalette.background,
          disabledForegroundColor: AppPalette.secondary,
          padding: const EdgeInsets.symmetric(vertical: 11),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
    );
  }

  Future<void> _sendInterest(String userId, String displayName) async {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('Send interest?'),
                content: Text('Send an interest to $displayName?'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Send interest'))
                ]));
    if (confirmed != true || !mounted) return;
    // Scoped to just this card's pending set, not the screen-wide `working`
    // flag, so sending one interest doesn't disable every other card's buttons.
    setState(() => _pendingInterest.add(userId));
    try {
      await widget.api
          .post('/interests/$userId', body: {}, authenticated: true);
      // The send endpoint only confirms success, not the new interest's id, so
      // fetch it from the sent list - needed later to withdraw this interest.
      try {
        final sent =
            await widget.api.get('/interests/sent', authenticated: true);
        final match = (sent['data'] is List ? sent['data'] : [])
            .whereType<Map>()
            .firstWhere((e) => (e['userId'] ?? '').toString() == userId,
                orElse: () => {});
        final interestId = (match['id'] ?? '').toString();
        if (interestId.isNotEmpty) interestIds[userId] = interestId;
      } catch (_) {}
      setState(() => interestStatuses[userId] = 'Pending');
      if (mounted) showTopToast(context, 'Interest sent successfully.');
    } catch (e) {
      if (mounted)
        showTopToast(context, friendlyErrorMessage(e),
            success: false);
    } finally {
      if (mounted) setState(() => _pendingInterest.remove(userId));
    }
  }

  Future<void> _withdrawInterest(String userId, String displayName) async {
    final interestId = interestIds[userId];
    if (interestId == null || interestId.isEmpty) return;
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('Withdraw interest?'),
                content: Text(
                    'Withdraw your interest in $displayName? They will no longer see it.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Withdraw'))
                ]));
    if (confirmed != true || !mounted) return;
    setState(() => _pendingInterest.add(userId));
    try {
      await widget.api.delete('/interests/$interestId', authenticated: true);
      setState(() {
        interestStatuses.remove(userId);
        interestIds.remove(userId);
      });
      if (mounted) showTopToast(context, 'Interest withdrawn.');
    } catch (e) {
      if (mounted)
        showTopToast(context, friendlyErrorMessage(e),
            success: false);
    } finally {
      if (mounted) setState(() => _pendingInterest.remove(userId));
    }
  }

  Future<void> _report(String userId) async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('Report profile'),
                content: TextField(
                    controller: reason,
                    maxLength: 2000,
                    maxLines: 4,
                    decoration: const InputDecoration(
                        hintText:
                            'Describe the issue in detail (at least 10 characters).')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Submit report'))
                ]));
    if (ok == true) {
      await run(() async {
        final value = reason.text.trim();
        if (value.length < 10)
          throw Exception('Please provide at least 10 characters of detail.');
        await widget.api.post('/reports/' + userId,
            body: {'reason': value}, authenticated: true);
        setState(() => notice = 'Report submitted.');
      });
    }
    reason.dispose();
  }

  Future<void> _block(String userId) async {
    const reasons = [
      'Not interested',
      'Inappropriate content',
      'Harassment or abusive behavior',
      'Fake or suspicious profile',
      'Other'
    ];
    String selected = reasons.first;
    final reason = await showDialog<String>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, setDialog) => AlertDialog(
                    title: const Text('Block profile'),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Text(
                          'You will no longer see this profile in your matches.'),
                      const SizedBox(height: 12),
                      PremiumSelectField<String>(
                          label: 'Reason',
                          value: selected,
                          options: reasons
                              .map((x) => PremiumSelectOption<String>(
                                  value: x, label: x))
                              .toList(),
                          onChanged: (v) =>
                              setDialog(() => selected = v ?? selected))
                    ]),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, selected),
                          child: const Text('Block'))
                    ])));
    if (reason == null) return;
    await run(() async {
      await widget.api.post('/blocks/' + userId,
          body: {'reason': reason}, authenticated: true);
      setState(() => notice = 'Profile blocked.');
      await load();
    });
  }

  List<Widget> profile() => [
        panel(Column(children: [
          field('First name', a),
          field('Last name', b),
          field('Date of birth (YYYY-MM-DD)', c),
          field('Gender', d),
          field('About me', e, lines: 4),
          button(
              'Save personal information',
              () => run(() async {
                    final r = await widget.api.patch('/user-profile/personal',
                        body: {
                          'personal': {
                            'firstName': a.text.trim(),
                            'lastName':
                                b.text.trim().isEmpty ? null : b.text.trim(),
                            'dateOfBirth': c.text.trim(),
                            'gender': d.text.trim(),
                            'timeOfBirth': data['timeOfBirth'],
                            'birthPlace': data['birthPlace'],
                            'birthCountryId': data['birthCountryId'],
                            'birthStateId': data['birthStateId'],
                            'birthCityId': data['birthCityId'],
                            'disabilityStatus':
                                data['disabilityStatus'] ?? false,
                            'disabilityDetails': data['disabilityDetails']
                          },
                          'physical': null,
                          'rowVersion': data['rowVersion']
                        },
                        authenticated: true);
                    if (r['success'] == false)
                      throw Exception(r['message'] ?? 'Unable to save.');
                    setState(() => notice = 'Personal information saved.');
                    await load();
                  })),
          const SizedBox(height: 8),
          button(
              'Save About Me',
              () => run(() async {
                    await widget.api.patch('/user-profile/about',
                        body: {
                          'aboutMe': e.text.trim(),
                          'rowVersion': data['rowVersion']
                        },
                        authenticated: true);
                    setState(() => notice = 'About Me saved.');
                    await load();
                  })),
          const SizedBox(height: 8),
          Text('Profile status: ' +
              (data['approvalStatus'] ?? 'Unknown').toString()),
          // Visibility is admin-only (the backend's /user-profile/visibility
          // endpoint is disabled) — shown read-only, with no user-facing toggle.
          Text('Visibility: ' +
              (data['visibilityStatus'] ?? 'Unknown').toString()),
          button(
              'Submit for review',
              () => run(() async {
                    await widget.api.post('/user-profile/submit-for-review',
                        body: {}, authenticated: true);
                    setState(() => notice = 'Profile submitted for review.');
                    await load();
                  })),
        ])),
      ];
  Widget prefField(String label, String key) {
    if (key == 'motherTongue') {
      final list = prefOptions[key] ?? const <Map<String, dynamic>>[];
      final current = prefFields[key]!.text;
      return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: PremiumSelectField<String>(
            label: label,
            value: list.any((x) => x['name']?.toString() == current)
                ? current
                : null,
            loading: _loadingPreferenceOptions.contains(key),
            errorText: _preferenceOptionErrors[key],
            options: list
                .map((x) => PremiumSelectOption<String>(
                    value: x['name'].toString(), label: x['name'].toString()))
                .toList(),
            onChanged: (v) => setState(() => prefFields[key]!.text = v ?? ''),
            emptyText: _preferenceOptionErrors[key] ??
                'No mother tongue options are available.',
          ));
    }
    const ids = {
      'religionId',
      'casteId',
      'subCasteId',
      'educationFieldId',
      'courseId',
      'qualificationId',
      'occupationId',
      'professionId',
      'countryId',
      'stateId',
      'cityId'
    };
    if (!ids.contains(key))
      return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: TextField(
              controller: prefFields[key],
              keyboardType: key.contains('Income')
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : TextInputType.text,
              decoration: InputDecoration(labelText: label, filled: true)));
    const parentKeys = <String, String>{
      'casteId': 'religionId',
      'subCasteId': 'casteId',
      'courseId': 'qualificationId',
      'educationFieldId': 'courseId',
      'professionId': 'occupationId',
      'stateId': 'countryId',
      'cityId': 'stateId'
    };
    final parent = parentKeys[key];
    final parentReady =
        parent == null || prefFields[parent]!.text.trim().isNotEmpty;
    final list = prefOptions[key] ?? const <Map<String, dynamic>>[];
    final current = int.tryParse(prefFields[key]!.text);
    final value =
        list.any((x) => (x['id'] as num?)?.toInt() == current) ? current : null;
    return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: PremiumSelectField<int>(
          label: label,
          value: value,
          enabled: parentReady,
          loading: _loadingPreferenceOptions.contains(key),
          errorText: _preferenceOptionErrors[key],
          options: list
              .map((x) => PremiumSelectOption<int>(
                  value: (x['id'] as num).toInt(), label: x['name'].toString()))
              .toList(),
          onChanged:
              parentReady ? (v) => _changePreferenceOption(key, v) : null,
          emptyText: _preferenceOptionErrors[key] ??
              'No $label options are available.',
        ));
  }

  Future<void> _fetchPrefOptions(String key, String path,
      {bool showLoading = false}) async {
    final token = (_preferenceOptionTokens[key] ?? 0) + 1;
    _preferenceOptionTokens[key] = token;
    if (showLoading && mounted)
      setState(() => _loadingPreferenceOptions.add(key));
    if (showLoading) _preferenceOptionErrors.remove(key);
    try {
      final r = await widget.api.get(path, authenticated: true);
      if (_preferenceOptionTokens[key] != token) return;
      final d = r['data'];
      prefOptions[key] = d is List
          ? d.whereType<Map>().map((raw) {
              final x = Map<String, dynamic>.from(raw);
              if (path.contains('/locations/countries'))
                return {'id': x['countryId'], 'name': x['countryName']};
              if (path.contains('/locations/states'))
                return {'id': x['stateId'], 'name': x['stateName']};
              if (path.contains('/locations/cities'))
                return {'id': x['cityId'], 'name': x['cityName']};
              return x;
            }).toList()
          : [];
      _preferenceOptionErrors.remove(key);
    } catch (error) {
      if (_preferenceOptionTokens[key] == token) {
        prefOptions[key] = [];
        _preferenceOptionErrors[key] =
            friendlyErrorMessage(error);
      }
    } finally {
      if (_preferenceOptionTokens[key] == token && mounted) {
        _loadingPreferenceOptions.remove(key);
        if (showLoading) setState(() {});
      }
    }
  }

  Future<void> _loadPreferenceOptions() async {
    final base = <String, String>{
      'religionId': '/reference-data/religions',
      'motherTongue': '/reference-data/mother-tongues',
      'qualificationId': '/reference-data/qualifications',
      'occupationId': '/reference-data/occupations',
      'countryId': '/locations/countries',
      'hobbyIds': '/reference-data/hobbies',
      'habitIds': '/reference-data/habits'
    };
    for (final e in base.entries) {
      await _fetchPrefOptions(e.key, e.value);
    }
    final religion = int.tryParse(prefFields['religionId']!.text),
        caste = int.tryParse(prefFields['casteId']!.text),
        qualification = int.tryParse(prefFields['qualificationId']!.text),
        course = int.tryParse(prefFields['courseId']!.text),
        occupation = int.tryParse(prefFields['occupationId']!.text),
        country = int.tryParse(prefFields['countryId']!.text),
        state = int.tryParse(prefFields['stateId']!.text);
    if (religion != null)
      await _fetchPrefOptions(
          'casteId', '/reference-data/castes?religionId=$religion');
    if (caste != null)
      await _fetchPrefOptions(
          'subCasteId', '/reference-data/sub-castes?casteId=$caste');
    if (qualification != null)
      await _fetchPrefOptions(
          'courseId', '/reference-data/courses?qualificationId=$qualification');
    if (course != null)
      await _fetchPrefOptions('educationFieldId',
          '/reference-data/education-fields?courseId=$course');
    if (occupation != null)
      await _fetchPrefOptions('professionId',
          '/reference-data/professions?occupationId=$occupation');
    if (country != null)
      await _fetchPrefOptions(
          'stateId', '/locations/states?countryId=$country');
    if (state != null)
      await _fetchPrefOptions('cityId', '/locations/cities?stateId=$state');
  }

  Future<void> _changePreferenceOption(String key, int? value) async {
    const clear = {
      'religionId': ['casteId', 'subCasteId'],
      'casteId': ['subCasteId'],
      'qualificationId': ['courseId', 'educationFieldId'],
      'courseId': ['educationFieldId'],
      'occupationId': ['professionId'],
      'countryId': ['stateId', 'cityId'],
      'stateId': ['cityId']
    };
    const next = <String, String>{
      'religionId': 'casteId',
      'casteId': 'subCasteId',
      'qualificationId': 'courseId',
      'courseId': 'educationFieldId',
      'occupationId': 'professionId',
      'countryId': 'stateId',
      'stateId': 'cityId'
    };
    final child = next[key];
    setState(() {
      prefFields[key]!.text = value?.toString() ?? '';
      for (final dependent in clear[key] ?? const <String>[]) {
        prefFields[dependent]!.clear();
        prefOptions[dependent] = [];
        _preferenceOptionErrors.remove(dependent);
        _loadingPreferenceOptions.remove(dependent);
        _preferenceOptionTokens[dependent] =
            (_preferenceOptionTokens[dependent] ?? 0) + 1;
      }
      if (value != null && child != null) _loadingPreferenceOptions.add(child);
    });
    if (value == null) return;
    if (child != null) {
      final route = switch (key) {
        'religionId' => '/reference-data/castes?religionId=$value',
        'casteId' => '/reference-data/sub-castes?casteId=$value',
        'qualificationId' => '/reference-data/courses?qualificationId=$value',
        'courseId' => '/reference-data/education-fields?courseId=$value',
        'occupationId' => '/reference-data/professions?occupationId=$value',
        'countryId' => '/locations/states?countryId=$value',
        _ => '/locations/cities?stateId=$value'
      };
      await _fetchPrefOptions(child, route, showLoading: true);
    }
  }

  List<(String, void Function())> get activePreferenceChips {
    final chips = <(String, void Function())>[];
    if (marital.isNotEmpty)
      chips.add((
        'Marital: ${kMaritalStatusLabels[marital] ?? marital}',
        () => marital = ''
      ));
    if (!adminAgeGapEnabled &&
        (a.text.trim().isNotEmpty || b.text.trim().isNotEmpty))
      chips.add((
        'Age: ${a.text.trim()}-${b.text.trim()}',
        () {
          a.clear();
          b.clear();
        }
      ));
    if (c.text.trim().isNotEmpty)
      chips.add(('Additional requirements', () => c.clear()));
    const labels = {
      'religionId': 'Religion',
      'casteId': 'Caste',
      'subCasteId': 'Sub-caste',
      'motherTongue': 'Mother tongue',
      'educationFieldId': 'Education',
      'courseId': 'Course',
      'qualificationId': 'Qualification',
      'occupationId': 'Work type',
      'professionId': 'Occupation',
      'workType': 'Work type',
      'minYearlyIncome': 'Min income',
      'maxYearlyIncome': 'Max income',
      'countryId': 'Country',
      'stateId': 'State',
      'cityId': 'City',
      'minHeightFeet': 'Min height ft',
      'minHeightInches': 'Min height in',
      'maxHeightFeet': 'Max height ft',
      'maxHeightInches': 'Max height in'
    };
    for (final entry in labels.entries) {
      if (prefFields[entry.key]!.text.trim().isNotEmpty)
        chips.add((entry.value, () => prefFields[entry.key]!.clear()));
    }
    if (selectedPrefHobbyIds.isNotEmpty)
      chips.add((
        'Hobbies (${selectedPrefHobbyIds.length})',
        () => selectedPrefHobbyIds.clear()
      ));
    if (selectedPrefHabitIds.isNotEmpty)
      chips.add((
        'Habits (${selectedPrefHabitIds.length})',
        () => selectedPrefHabitIds.clear()
      ));
    return chips;
  }

  Future<void> _savePartnerPreferences() async {
    final lo = int.tryParse(a.text), hi = int.tryParse(b.text);
    if (!adminAgeGapEnabled) {
      if (lo != null && hi != null && lo > hi)
        throw Exception('Minimum partner age cannot exceed maximum age.');
      if ((lo != null && lo < 18) || (hi != null && hi < 18))
        throw Exception('Minimum partner age is 18.');
    }
    final minIncomeLpa = num.tryParse(prefFields['minYearlyIncome']!.text),
        maxIncomeLpa = num.tryParse(prefFields['maxYearlyIncome']!.text);
    if (minIncomeLpa != null &&
        maxIncomeLpa != null &&
        minIncomeLpa > maxIncomeLpa)
      throw Exception('Minimum income cannot exceed maximum income.');
    final minIncome =
        minIncomeLpa == null ? null : (minIncomeLpa * 100000).round();
    final maxIncome =
        maxIncomeLpa == null ? null : (maxIncomeLpa * 100000).round();
    for (final key in ['minHeightFeet', 'maxHeightFeet']) {
      final value = int.tryParse(prefFields[key]!.text);
      if (value != null && (value < 4 || value > 7))
        throw Exception('Height in feet must be between 4 and 7.');
    }
    for (final key in ['minHeightInches', 'maxHeightInches']) {
      final value = int.tryParse(prefFields[key]!.text);
      if (value != null && (value < 0 || value > 11))
        throw Exception('Height inches must be between 0 and 11.');
    }
    try {
      await widget.api.put('/partner-preferences',
          body: {
            'preferredGender': choice.isEmpty ? null : choice,
            'maritalStatus': marital.isEmpty ? null : marital,
            'additionalRequirements':
                c.text.trim().isEmpty ? null : c.text.trim(),
            'rowVersion': data['rowVersion'],
            'age': adminAgeGapEnabled ? null : {'minAge': lo, 'maxAge': hi},
            'height': {
              'minFeet': int.tryParse(prefFields['minHeightFeet']!.text),
              'minInches': int.tryParse(prefFields['minHeightInches']!.text),
              'maxFeet': int.tryParse(prefFields['maxHeightFeet']!.text),
              'maxInches': int.tryParse(prefFields['maxHeightInches']!.text)
            },
            'community': {
              'religionId': int.tryParse(prefFields['religionId']!.text),
              'casteId': int.tryParse(prefFields['casteId']!.text),
              'subCasteId': int.tryParse(prefFields['subCasteId']!.text),
              'motherTongue': prefFields['motherTongue']!.text.trim().isEmpty
                  ? null
                  : prefFields['motherTongue']!.text.trim()
            },
            'career': {
              'educationFieldId':
                  int.tryParse(prefFields['educationFieldId']!.text),
              'courseId': int.tryParse(prefFields['courseId']!.text),
              'qualificationId':
                  int.tryParse(prefFields['qualificationId']!.text),
              'occupationId': int.tryParse(prefFields['occupationId']!.text),
              'professionId': int.tryParse(prefFields['professionId']!.text),
              'workType': prefFields['workType']!.text.trim().isEmpty
                  ? null
                  : prefFields['workType']!.text.trim(),
              'minYearlyIncome': minIncome,
              'maxYearlyIncome': maxIncome
            },
            'location': {
              'countryId': int.tryParse(prefFields['countryId']!.text),
              'stateId': int.tryParse(prefFields['stateId']!.text),
              'cityId': int.tryParse(prefFields['cityId']!.text)
            },
            'lifestyle': {
              'hobbyIds': selectedPrefHobbyIds.toList(),
              'habitIds': selectedPrefHabitIds.toList()
            },
          },
          authenticated: true);
      setState(() => notice = 'Partner preferences saved.');
      await load();
    } on ApiException catch (e) {
      if (e.statusCode == 409) {
        await load();
        if (mounted)
          setState(() => notice =
              'Your filters were updated on another device. The latest saved filters have been loaded; your conflicting changes were not saved.');
        return;
      }
      rethrow;
    }
  }

  Future<void> _resetPartnerPreferences() async {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('Reset preferences?'),
                content:
                    const Text('This clears every saved partner preference.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Reset'))
                ]));
    if (confirmed != true) return;
    await run(() async {
      a.clear();
      b.clear();
      c.clear();
      marital = '';
      for (final c2 in prefFields.values) {
        c2.clear();
      }
      selectedPrefHobbyIds.clear();
      selectedPrefHabitIds.clear();
      try {
        await widget.api.put('/partner-preferences',
            body: {
              'preferredGender': choice.isEmpty ? null : choice,
              'maritalStatus': null,
              'additionalRequirements': null,
              'rowVersion': data['rowVersion'],
              'age': null,
              'height': null,
              'community': null,
              'career': null,
              'location': null,
              'lifestyle': null,
            },
            authenticated: true);
        setState(() => notice = 'Partner preferences reset.');
        await load();
      } on ApiException catch (e) {
        if (e.statusCode == 409) {
          await load();
          if (mounted)
            setState(() => notice =
                'Your filters changed on another device. The latest saved filters have been restored; reset was not applied.');
          return;
        }
        rethrow;
      }
    });
  }

  List<Widget> preferences() => [
        const UserSectionHeader(
            title: 'Partner preferences',
            subtitle: 'Set the qualities and values that matter most to you.'),
        panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          sectionLabel('BASIC PREFERENCES'),
          Text(
              'Match gender: ${choice.isEmpty ? 'All members' : '${choice} profiles'}',
              style:
                  const TextStyle(color: AppPalette.secondary, fontSize: 12)),
          const SizedBox(height: 10),
          PremiumSelectField<String>(
            label: 'Preferred marital status',
            value: marital,
            options: [
              const PremiumSelectOption(value: '', label: 'Any status'),
              ...kMaritalStatusOptions.map((v) => PremiumSelectOption(
                  value: v, label: kMaritalStatusLabels[v] ?? v)),
            ],
            onChanged: (x) => setState(() => marital = x ?? ''),
          ),
          const SizedBox(height: 10),
          if (adminAgeGapEnabled)
            const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: Text('Age is matched automatically for all members.',
                    style: TextStyle(
                        color: AppPalette.secondary,
                        fontSize: 11,
                        fontStyle: FontStyle.italic)))
          else
            Row(children: [
              Expanded(
                  child:
                      field('Minimum age', a, keyboard: TextInputType.number)),
              const SizedBox(width: 10),
              Expanded(
                  child:
                      field('Maximum age', b, keyboard: TextInputType.number))
            ]),
          field('Additional requirements', c, lines: 3),
          if (activePreferenceChips.isNotEmpty)
            Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: activePreferenceChips
                        .map((chip) => Chip(
                            label: Text(chip.$1,
                                style: const TextStyle(fontSize: 10)),
                            onDeleted: () => setState(chip.$2),
                            deleteIconColor: AppPalette.secondary,
                            backgroundColor: AppPalette.background,
                            side: const BorderSide(color: AppPalette.border)))
                        .toList())),
        ])),
        panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          sectionLabel('HEIGHT & COMMUNITY'),
          prefField('Minimum height (feet)', 'minHeightFeet'),
          prefField('Minimum height (inches)', 'minHeightInches'),
          prefField('Maximum height (feet)', 'maxHeightFeet'),
          prefField('Maximum height (inches)', 'maxHeightInches'),
          const Divider(height: 22),
          prefField('Religion', 'religionId'),
          prefField('Caste', 'casteId'),
          prefField('Sub-caste', 'subCasteId'),
          prefField('Mother tongue', 'motherTongue'),
        ])),
        panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          sectionLabel('EDUCATION & CAREER'),
          // Field keys and API mapping intentionally remain unchanged.
          prefField('Education Level', 'educationFieldId'),
          prefField('Course / Degree', 'courseId'),
          prefField('Qualification', 'qualificationId'),
          prefField('Work Type', 'occupationId'),
          prefField('Occupation', 'professionId'),
          prefField('Work type text', 'workType'),
          prefField('Minimum yearly income (LPA)', 'minYearlyIncome'),
          prefField('Maximum yearly income (LPA)', 'maxYearlyIncome'),
        ])),
        panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          sectionLabel('LOCATION & LIFESTYLE'),
          prefField('Country', 'countryId'),
          prefField('State', 'stateId'),
          prefField('City', 'cityId'),
          const Divider(height: 22),
          lifestyleChips('Hobbies', prefOptions['hobbyIds'] ?? const [],
              selectedPrefHobbyIds,
              loading: _loadingPreferenceOptions.contains('hobbyIds')),
          lifestyleChips('Habits', prefOptions['habitIds'] ?? const [],
              selectedPrefHabitIds,
              loading: _loadingPreferenceOptions.contains('habitIds')),
        ])),
        panel(Column(children: [
          button('Save preferences', () => run(_savePartnerPreferences)),
          const SizedBox(height: 7),
          SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                  onPressed: working ? null : _resetPartnerPreferences,
                  icon: const Icon(Icons.restart_alt_rounded, size: 16),
                  label: const Text('Reset preferences'))),
        ])),
      ];
  Future<void> searchConnections() async {
    if (!mounted) return;
    if (b.text.trim().isEmpty) {
      setState(() => connections = []);
      return;
    }
    try {
      final r = await widget.api.get(
          '/interests/connections/search?q=' +
              Uri.encodeQueryComponent(b.text.trim()),
          authenticated: true);
      if (!mounted) return;
      final d = r['data'];
      setState(() => connections = d is List
          ? d.whereType<Map>().map((x) => Map<String, dynamic>.from(x)).toList()
          : []);
    } catch (e) {
      if (mounted) setState(() => error = friendlyErrorMessage(e));
    }
  }

  Future<void> startChat(Map<String, dynamic> user) async {
    final userId = (user['userId'] ?? '').toString();
    if (userId.isEmpty) return;
    await run(() async {
      await widget.api
          .post('/conversations/$userId', body: {}, authenticated: true);
      await load();
    });
  }

  List<Widget> messages() => [
        field('Search conversations', a),
        panel(Column(children: [
          field('Search accepted connections', b),
          button('Find connections', searchConnections)
        ])),
        ...connections.map((u) => panel(key: ValueKey((u['userId'] ?? '').toString()), Row(children: [
              const Icon(Icons.person_outline_rounded,
                  size: 21, color: AppPalette.gold),
              const SizedBox(width: 11),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('${u['firstName'] ?? ''} ${u['lastName'] ?? ''}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppPalette.darkMaroon)),
                    Text(
                        [u['profession'], u['cityName']]
                            .where((x) => x != null && x.toString().isNotEmpty)
                            .join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 11, color: AppPalette.secondary))
                  ])),
              TextButton.icon(
                  onPressed: working ? null : () => startChat(u),
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 15),
                  label: const Text('Message'))
            ]))),
        if (items
            .where((c) => (c['otherUserName'] ?? '')
                .toString()
                .toLowerCase()
                .contains(a.text.toLowerCase()))
            .isEmpty)
          panel(Column(children: [
            const Icon(Icons.chat_bubble_outline_rounded,
                size: 34, color: AppPalette.gold),
            const SizedBox(height: 8),
            const Text('No conversations found.')
          ])),
        ...items
            .where((c) => (c['otherUserName'] ?? '')
                .toString()
                .toLowerCase()
                .contains(a.text.toLowerCase()))
            .toList()
            .asMap()
            .entries
            .map((entry) {
          final c = entry.value;
          final unread = ((c['unreadCount'] as num?)?.toInt() ?? 0) > 0;
          final avatar =
              conversationAvatars[(c['otherUserId'] ?? '').toString()];
          return AdminFadeIn(
              key: ValueKey((c['id'] ?? '').toString()),
              delay: Duration(milliseconds: 20 * entry.key),
              child: panel(InkWell(
                  onTap: () => openConversation(c),
                  borderRadius: BorderRadius.circular(12),
                  child: Row(children: [
                    Container(
                        width: 46,
                        height: 54,
                        decoration: BoxDecoration(
                            color: AppPalette.background,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppPalette.border)),
                        clipBehavior: Clip.antiAlias,
                        child: avatar == null
                            ? const Icon(Icons.person_outline_rounded,
                                color: AppPalette.maroon)
                            : Image.memory(avatar, fit: BoxFit.cover)),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(c['otherUserName']?.toString() ?? 'Member',
                              style: TextStyle(
                                  fontWeight: unread
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: AppPalette.darkMaroon)),
                          Text(c['lastMessage']?.toString() ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: AppPalette.secondary, fontSize: 12)),
                        ])),
                    if (unread)
                      Container(
                          margin: const EdgeInsets.only(left: 6),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                              color: AppPalette.maroon,
                              borderRadius: BorderRadius.circular(20)),
                          child: Text(
                              (c['unreadCount'] as num).toInt().toString(),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700))),
                    PopupMenuButton<String>(
                        icon: const Icon(Icons.more_vert,
                            size: 18, color: AppPalette.secondary),
                        onSelected: (v) =>
                            deleteConversation(c['id'].toString()),
                        itemBuilder: (_) => const [
                              PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Delete conversation'))
                            ]),
                  ]))));
        }),
        if (a.text.isEmpty &&
            conversationsTotal != null &&
            items.length < conversationsTotal!)
          Center(
              child: TextButton(
                  onPressed: loadingMoreConversations
                      ? null
                      : loadMoreConversations,
                  child: Text(
                      loadingMoreConversations ? 'Loading…' : 'Load more'))),
      ];
  Future<void> deleteConversation(String id) async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('Delete conversation?'),
                content: const Text(
                    'This removes the conversation from your inbox.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Delete'))
                ]));
    if (yes != true) return;
    await run(() async {
      await widget.api.delete('/conversations/$id', authenticated: true);
      await load();
    });
  }

  Future<void> openConversation(Map<String, dynamic> c) async {
    final avatar = conversationAvatars[(c['otherUserId'] ?? '').toString()];
    await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => _ConversationSheet(
            api: widget.api, conversation: c, avatar: avatar));
    if (mounted) await load();
  }

  List<Widget> support() => [
        panel(Column(children: [
          field('Describe your question or issue', a, lines: 4),
          button(
              'Send query',
              () => run(() async {
                    if (a.text.trim().isEmpty)
                      throw Exception('Please enter your query.');
                    await widget.api.post('/support/tickets',
                        body: {'message': a.text.trim()}, authenticated: true);
                    a.clear();
                    setState(() => notice = 'Your query has been sent.');
                    await load();
                  })),
        ])),
        sectionLabel('My queries'),
        if (items.isEmpty)
          panel(Column(children: [
            const Icon(Icons.support_agent_outlined,
                size: 34, color: AppPalette.gold),
            const SizedBox(height: 8),
            const Text('No queries yet.')
          ])),
        ...items.asMap().entries.map((entry) {
          final t = entry.value;
          final open = (t['status']?.toString() ?? 'Open') != 'Closed' &&
              (t['status']?.toString() ?? '') != 'Resolved';
          final statusColor = open ? AppPalette.gold : const Color(0xFF287A55);
          return AdminFadeIn(
              key: ValueKey((t['id'] ?? '').toString()),
              delay: Duration(milliseconds: 25 * entry.key),
              child: panel(Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Icon(
                          open
                              ? Icons.hourglass_top_rounded
                              : AppIcons.taskDone,
                          size: 15,
                          color: statusColor),
                      const SizedBox(width: 6),
                      Text(t['status']?.toString() ?? 'Open',
                          style: TextStyle(
                              color: statusColor,
                              fontWeight: FontWeight.w700,
                              fontSize: 12)),
                    ]),
                    const SizedBox(height: 6),
                    Text(t['message']?.toString() ?? ''),
                    if (t['adminReply'] != null)
                      Container(
                          margin: const EdgeInsets.only(top: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                              color: AppPalette.champagne.withValues(alpha: .3),
                              borderRadius: BorderRadius.circular(10)),
                          child: Text(
                              'Admin reply: ' + t['adminReply'].toString(),
                              style: const TextStyle(fontSize: 12))),
                  ])));
        }),
      ];
  String _dateLabel(dynamic raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '');
    if (date == null) return 'Not available';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  List<Widget> plans() => [
        panel(Row(children: [
          const Icon(Icons.workspace_premium_outlined,
              size: 22, color: AppPalette.gold),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(
                    data.isEmpty
                        ? 'No current subscription.'
                        : 'Current plan: ${data['planName'] ?? 'Free'} · ${data['isExpired'] == true ? 'Expired' : 'Active'}',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppPalette.darkMaroon)),
                if (data['expiresAtUtc'] != null)
                  Text('Expires: ${_dateLabel(data['expiresAtUtc'])}',
                      style: const TextStyle(
                          fontSize: 12, color: AppPalette.secondary)),
                if (data['expiresAtUtc'] != null && data['isExpired'] != true)
                  Text(
                      '${DateTime.tryParse(data['expiresAtUtc'].toString())?.difference(DateTime.now()).inDays.clamp(0, 9999) ?? 0} days remaining',
                      style: const TextStyle(
                          fontSize: 12, color: AppPalette.secondary)),
              ])),
        ])),
        if (items.isEmpty)
          panel(const Text('No active plans are currently available.')),
        ...items.asMap().entries.map((entry) {
          final p = entry.value;
          final isCurrent = (data['planName']?.toString() ?? '') ==
                  (p['name']?.toString() ?? '') &&
              data['isExpired'] != true &&
              (data['planName'] ?? '').toString().isNotEmpty;
          return AdminFadeIn(
              key: ValueKey((p['id'] ?? '').toString()),
              delay: Duration(milliseconds: 30 * entry.key),
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                    color: AppPalette.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: isCurrent ? AppPalette.gold : AppPalette.border,
                        width: isCurrent ? 1.5 : 1)),
                child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(
                                child: Text(p['name']?.toString() ?? 'Plan',
                                    style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                        color: AppPalette.darkMaroon))),
                            if (isCurrent)
                              const UserStatusPill(
                                  label: 'CURRENT PLAN',
                                  color: AppPalette.gold),
                          ]),
                          const SizedBox(height: 4),
                          Text(
                              '₹' +
                                  (p['price'] ?? '').toString() +
                                  ' / ' +
                                  (p['durationMonths'] ?? '').toString() +
                                  ' months',
                              style: const TextStyle(
                                  color: AppPalette.gold,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15)),
                          const SizedBox(height: 6),
                          if ((p['shortDescription'] ?? '')
                              .toString()
                              .isNotEmpty)
                            Text(p['shortDescription'].toString(),
                                style: const TextStyle(
                                    color: AppPalette.secondary, fontSize: 12)),
                          if ((p['description'] ?? '')
                              .toString()
                              .trim()
                              .isNotEmpty)
                            Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(p['description'].toString())),
                          if (p['features'] is List)
                            Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: (p['features'] as List)
                                        .map((f) => Padding(
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 2),
                                            child: Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  const Icon(AppIcons.taskDone,
                                                      size: 14,
                                                      color: Color(0xFF287A55)),
                                                  const SizedBox(width: 6),
                                                  Expanded(
                                                      child: Text(f.toString(),
                                                          style:
                                                              const TextStyle(
                                                                  fontSize:
                                                                      12.5)))
                                                ])))
                                        .toList())),
                          const SizedBox(height: 12),
                          button(
                              isCurrent
                                  ? 'Renew this plan'
                                  : 'Choose this plan',
                              () => _purchasePlan(p)),
                        ])),
              ));
        }),
        panel(Column(children: [
          const Icon(Icons.phone_outlined, size: 24, color: AppPalette.gold),
          const SizedBox(height: 8),
          const Text(
              'Having trouble with payment? Contact us and our team will help activate your plan.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppPalette.secondary, fontSize: 12)),
          const SizedBox(height: 10),
        ])),
      ];
  Future<void> _purchasePlan(Map<String, dynamic> plan) async {
    final planId = (plan['id'] ?? '').toString();
    if (planId.isEmpty) return;
    final activated = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => PaymentCheckoutScreen(
          api: widget.api,
          planId: planId,
          planName: plan['name']?.toString() ?? 'Plan'),
    ));
    if (activated == true) await refresh();
  }
}

class _ConversationSheet extends StatefulWidget {
  const _ConversationSheet(
      {required this.api, required this.conversation, this.avatar});
  final ApiClient api;
  final Map<String, dynamic> conversation;
  final Uint8List? avatar;
  @override
  State<_ConversationSheet> createState() => _ConversationSheetState();
}

class _ConversationSheetState extends State<_ConversationSheet> {
  bool loading = true, sending = false;
  List<Map<String, dynamic>> messages = [];
  final text = TextEditingController();
  String? error;
  late final ChatRealtimeService realtime;
  String get id => widget.conversation['id'].toString();
  @override
  void initState() {
    super.initState();
    realtime = ChatRealtimeService(
        api: widget.api,
        onMessage: _onRealtimeMessage,
        onMessageDeleted: _onRealtimeDelete);
    load();
    _connectRealtime();
  }

  @override
  void dispose() {
    unawaited(realtime.dispose());
    text.dispose();
    super.dispose();
  }

  Future<void> _connectRealtime() async {
    try {
      await realtime.connect();
      await realtime.joinConversation(id);
    } catch (e) {
      if (mounted)
        setState(() => error =
            'Live chat is unavailable right now. You can still send messages; reopen the conversation to reconnect.');
    }
  }

  Future<void> _markConversationRead() async {
    try {
      await widget.api
          .put('/conversations/$id/read', body: {}, authenticated: true);
    } catch (e) {
      if (mounted)
        setState(() => error =
            'Message received, but the read status could not be updated.');
    }
  }

  void _onRealtimeMessage(Map<String, dynamic> message) {
    if (message['conversationId']?.toString() != id || !mounted) return;
    setState(() {
      if (!messages.any((m) => m['id'] == message['id'])) messages.add(message);
    });
    unawaited(_markConversationRead());
  }

  void _onRealtimeDelete(String messageId, String conversationId) {
    if (conversationId != id || !mounted) return;
    setState(
        () => messages.removeWhere((m) => m['id']?.toString() == messageId));
  }

  Future<void> load() async {
    try {
      final r = await widget.api.get(
          '/conversations/' + id + '/messages?take=50',
          authenticated: true);
      final d = r['data'];
      messages = d is List
          ? d.whereType<Map>().map((x) => Map<String, dynamic>.from(x)).toList()
          : [];
      await widget.api
          .put('/conversations/' + id + '/read', body: {}, authenticated: true);
    } catch (e) {
      error = friendlyErrorMessage(e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> loadOlder() async {
    if (messages.isEmpty) return;
    final before = messages.first['id']?.toString();
    if (before == null) return;
    try {
      final r = await widget.api.get(
          '/conversations/$id/messages?take=50&before=$before',
          authenticated: true);
      final d = r['data'];
      final older = d is List
          ? d.whereType<Map>().map((x) => Map<String, dynamic>.from(x)).toList()
          : <Map<String, dynamic>>[];
      if (mounted) setState(() => messages = [...older, ...messages]);
    } catch (e) {
      if (mounted) setState(() => error = friendlyErrorMessage(e));
    }
  }

  Future<void> send() async {
    if (!mounted || text.text.trim().isEmpty) return;
    setState(() => sending = true);
    try {
      await widget.api.post('/conversations/' + id + '/messages',
          body: {'content': text.text.trim()}, authenticated: true);
      if (!mounted) return;
      text.clear();
      await load();
    } catch (e) {
      if (mounted) setState(() => error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> deleteMessage(String messageId) async {
    try {
      await widget.api.delete('/conversations/$id/messages/$messageId',
          authenticated: true);
      await load();
    } catch (e) {
      if (mounted) setState(() => error = friendlyErrorMessage(e));
    }
  }

  bool isOwnMessage(Map<String, dynamic> message) =>
      message['senderUserId']?.toString() ==
      SessionStore.instance.current?.userId;
  String _bubbleTime(dynamic raw) {
    final d = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    if (d == null) return '';
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour >= 12 ? 'PM' : 'AM'}';
  }

  // WhatsApp-style bubble: own messages right-aligned on a maroon/gold
  // background, the other side's left-aligned on a plain surface card,
  // matching MessagesPage.tsx's .msg-bubble / mine styling.
  Widget _messageBubble(Map<String, dynamic> m) {
    final mine = isOwnMessage(m);
    final bubble = Container(
      constraints:
          BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .72),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: mine ? AppPalette.maroon : AppPalette.surface,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(14),
          topRight: const Radius.circular(14),
          bottomLeft: Radius.circular(mine ? 14 : 3),
          bottomRight: Radius.circular(mine ? 3 : 14),
        ),
        border: mine ? null : Border.all(color: AppPalette.border),
        boxShadow: [
          BoxShadow(
              color: AppPalette.darkMaroon.withValues(alpha: .05),
              blurRadius: 4,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(m['content']?.toString() ?? '',
            style: TextStyle(
                color: mine ? Colors.white : AppPalette.ink,
                fontSize: 14,
                height: 1.35)),
        const SizedBox(height: 3),
        Text(_bubbleTime(m['sentAtUtc']),
            style: TextStyle(
                color: mine ? AppPalette.champagne : AppPalette.secondary,
                fontSize: 10)),
      ]),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment:
            mine ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          GestureDetector(
              onLongPress:
                  mine ? () => deleteMessage(m['id'].toString()) : null,
              child: bubble),
        ],
      ),
    );
  }

  // The sheet's fixed-height SizedBox does not shrink for the keyboard on
  // its own, which left the message input hidden behind it - padding the
  // whole sheet by the live keyboard inset (and dropping that much off the
  // list instead) keeps the input and the send button above the keyboard.
  @override
  Widget build(BuildContext context) => AnimatedPadding(
      duration: const Duration(milliseconds: 120),
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
          child: SizedBox(
              height: MediaQuery.of(context).size.height * .8,
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(children: [
                    Container(
                        width: 34,
                        height: 42,
                        decoration: BoxDecoration(
                            color: AppPalette.background,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: AppPalette.border)),
                        clipBehavior: Clip.antiAlias,
                        child: widget.avatar == null
                            ? const Icon(Icons.person_outline_rounded,
                                color: AppPalette.maroon, size: 18)
                            : Image.memory(widget.avatar!, fit: BoxFit.cover)),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text(
                            widget.conversation['otherUserName']?.toString() ??
                                'Conversation',
                            style:
                                const TextStyle(fontWeight: FontWeight.w600))),
                    IconButton(
                        tooltip: 'Close conversation',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close,
                            color: AppPalette.darkMaroon)),
                  ]),
                ),
                if (error != null)
                  Text(error!, style: const TextStyle(color: AppPalette.error)),
                if (messages.length >= 50)
                  TextButton(
                      onPressed: loading ? null : loadOlder,
                      child: const Text('Load older messages')),
                Expanded(
                    child: loading
                        ? const Center(child: CircularProgressIndicator())
                        : ListView(
                            reverse: true,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 12),
                            children: messages.reversed
                                .map((m) => _messageBubble(m))
                                .toList())),
                Padding(
                    padding: const EdgeInsets.all(10),
                    child: Row(children: [
                      Expanded(
                          child: TextField(
                              controller: text,
                              decoration: const InputDecoration(
                                  hintText: 'Write a message'))),
                      IconButton(
                          onPressed: sending ? null : send,
                          icon:
                              const Icon(Icons.send, color: AppPalette.maroon))
                    ])),
              ]))));
}

/// Sponsored ad shown in the Discover feed - the whole creative shows
/// properly (BoxFit.contain, never cropped), and a real video plays for
/// video campaigns rather than a static placeholder icon.
class _AdCard extends StatefulWidget {
  const _AdCard(
      {super.key,
      required this.companyName,
      required this.photoBytes,
      required this.videoPath,
      required this.preferVideo});
  final String companyName;
  final Uint8List? photoBytes;
  final String? videoPath;
  // Which media to show first when both are present (whichever has fewer
  // views so far, per the server) - the other stays available as a fallback
  // if this one fails to actually load.
  final bool preferVideo;

  @override
  State<_AdCard> createState() => _AdCardState();
}

class _AdCardState extends State<_AdCard> {
  VideoPlayerController? _controller;
  bool _videoFailed = false;

  /// What the impression recorder should count this slot as, based on what
  /// actually ended up on screen - not just which URLs were available.
  bool get isShowingVideo =>
      widget.preferVideo ? !(_videoFailed && widget.photoBytes != null) : widget.videoPath != null && widget.photoBytes == null;
  // Starts false (assumed off-screen) since the whole discover() list is
  // built eagerly - the very next post-frame visibility check (already run
  // right after ads load, see _checkAdVisibility) flips this true only for
  // cards actually on screen, so a video never autoplays with sound before
  // its card is genuinely visible.
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    final path = widget.videoPath;
    // Only actually creates/autoplays the video when it's the one meant to be
    // shown - preferred, or the only media available - so a de-prioritized
    // video sitting behind a shown photo never plays its audio unseen.
    final shouldLoadVideo = widget.preferVideo || widget.photoBytes == null;
    if (path != null && shouldLoadVideo) {
      final token = SessionStore.instance.current?.accessToken;
      final controller = VideoPlayerController.networkUrl(
        AppConfig.endpoint(path),
        httpHeaders: token == null || token.isEmpty
            ? const {}
            : {'Authorization': 'Bearer $token'},
      );
      _controller = controller;
      controller.initialize().then((_) {
        if (!mounted) return;
        controller.setLooping(true);
        if (_visible) controller.play();
        setState(() {});
      }).catchError((_) {
        if (!mounted) return;
        setState(() => _videoFailed = true);
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  /// Called by the discover() scroll-visibility check - only the video of a
  /// card actually on screen plays (and has audio), so scrolling past
  /// several ad slots at once never leaves more than one video's sound
  /// playing at a time.
  void setVisible(bool visible) {
    if (_visible == visible) return;
    _visible = visible;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (visible) {
      controller.play();
    } else {
      controller.pause();
    }
  }

  Future<void> _openPreview() async {
    final controller = _controller;
    final wasPlaying = controller?.value.isPlaying ?? false;
    await controller?.pause();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
          insetPadding: const EdgeInsets.all(16),
          child: _AdPreviewDialog(
              companyName: widget.companyName,
              photoBytes: widget.photoBytes,
              videoPath: widget.videoPath,
              preferVideo: widget.preferVideo)),
    );
    if (mounted && wasPlaying && _visible) await controller?.play();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final videoReady = controller != null && controller.value.isInitialized;
    // Built only when there actually is a controller - a photo-only ad
    // (videoPath == null) never gets one, and `VideoPlayer(controller!)`
    // would otherwise throw immediately on every build of that card.
    final video = controller == null
        ? null
        : FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
                width: controller.value.size.width,
                height: controller.value.size.height,
                child: VideoPlayer(controller)));
    final photo = widget.photoBytes == null
        ? null
        : Image.memory(widget.photoBytes!,
            fit: BoxFit.contain,
            errorBuilder: (c, e, s) => const Icon(Icons.campaign_outlined,
                size: 40, color: AppPalette.maroon));

    Widget media;
    if (widget.preferVideo) {
      // Never shows the photo first and then swaps to video once it loads -
      // only falls back to it if the video demonstrably failed.
      if (videoReady) {
        media = video!;
      } else if (_videoFailed && photo != null) {
        media = photo;
      } else if (controller != null) {
        media = const Center(child: CircularProgressIndicator(strokeWidth: 2));
      } else {
        media = const Icon(Icons.campaign_outlined,
            size: 40, color: AppPalette.maroon);
      }
    } else if (photo != null) {
      media = photo;
    } else if (videoReady) {
      media = video!;
    } else if (controller != null) {
      media = const Center(child: CircularProgressIndicator(strokeWidth: 2));
    } else {
      media = const Icon(Icons.campaign_outlined,
          size: 40, color: AppPalette.maroon);
    }
    return GestureDetector(
        onTap: _openPreview,
        child: Container(
          decoration: BoxDecoration(
            color: AppPalette.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppPalette.border.withValues(alpha: .9)),
            boxShadow: [
              BoxShadow(
                  color: AppPalette.darkMaroon.withValues(alpha: .055),
                  blurRadius: 18,
                  offset: const Offset(0, 7))
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              height: 196,
              width: double.infinity,
              child: Stack(fit: StackFit.expand, children: [
                ColoredBox(
                    color: AppPalette.background, child: Center(child: media)),
                Positioned(
                  left: 12,
                  top: 12,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                        color: AppPalette.surface.withValues(alpha: .96),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: AppPalette.gold.withValues(alpha: .5))),
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.campaign_rounded,
                          size: 13, color: AppPalette.maroon),
                      SizedBox(width: 5),
                      Text('SPONSORED',
                          style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: .7,
                              color: AppPalette.maroon)),
                    ]),
                  ),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 12, 15, 14),
              child: SizedBox(
                  width: double.infinity,
                  child: Text(widget.companyName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppPalette.darkMaroon,
                          fontSize: 15))),
            ),
          ]),
        ));
  }
}

/// Fullscreen popup opened when the member taps a sponsored ad card - shows
/// the same photo/video larger, with a tap-to-play/pause video so it never
/// autoplays with sound twice (once in the feed card, once here).
class _AdPreviewDialog extends StatefulWidget {
  const _AdPreviewDialog(
      {required this.companyName,
      required this.photoBytes,
      required this.videoPath,
      required this.preferVideo});
  final String companyName;
  final Uint8List? photoBytes;
  final String? videoPath;
  final bool preferVideo;

  @override
  State<_AdPreviewDialog> createState() => _AdPreviewDialogState();
}

class _AdPreviewDialogState extends State<_AdPreviewDialog> {
  VideoPlayerController? _controller;
  bool _videoFailed = false;

  @override
  void initState() {
    super.initState();
    final path = widget.videoPath;
    // Only actually creates/autoplays the video when it's the one meant to be
    // shown - preferred, or the only media available - so a de-prioritized
    // video sitting behind a shown photo never plays its audio unseen.
    final shouldLoadVideo = widget.preferVideo || widget.photoBytes == null;
    if (path != null && shouldLoadVideo) {
      final token = SessionStore.instance.current?.accessToken;
      final controller = VideoPlayerController.networkUrl(
        AppConfig.endpoint(path),
        httpHeaders: token == null || token.isEmpty
            ? const {}
            : {'Authorization': 'Bearer $token'},
      );
      _controller = controller;
      controller.initialize().then((_) {
        if (!mounted) return;
        controller
          ..setLooping(true)
          ..play();
        setState(() {});
      }).catchError((_) {
        if (!mounted) return;
        setState(() => _videoFailed = true);
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    Widget media;
    if (controller != null && controller.value.isInitialized) {
      media = GestureDetector(
        onTap: () =>
            controller.value.isPlaying ? controller.pause() : controller.play(),
        child: AspectRatio(
          aspectRatio: controller.value.aspectRatio,
          child: Stack(alignment: Alignment.center, children: [
            VideoPlayer(controller),
            AnimatedBuilder(
              animation: controller,
              builder: (context, _) => controller.value.isPlaying
                  ? const SizedBox.shrink()
                  : Container(
                      padding: const EdgeInsets.all(14),
                      decoration: const BoxDecoration(
                          color: Colors.black45, shape: BoxShape.circle),
                      child: const Icon(Icons.play_arrow,
                          color: Colors.white, size: 32)),
            ),
          ]),
        ),
      );
    } else if (widget.photoBytes != null) {
      media = Image.memory(widget.photoBytes!, fit: BoxFit.contain);
    } else {
      media = const Padding(
          padding: EdgeInsets.all(40),
          child: Center(child: CircularProgressIndicator()));
    }
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
              child: Text(widget.companyName,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: AppPalette.darkMaroon))),
          IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close)),
        ]),
        const SizedBox(height: 8),
        ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 480), child: media),
      ]),
    );
  }
}

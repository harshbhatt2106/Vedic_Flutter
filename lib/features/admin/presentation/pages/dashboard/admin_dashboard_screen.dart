import 'package:flutter/material.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../../../core/errors/friendly_error_message.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({
    super.key,
    required this.apiClient,
    required this.userName,
    required this.onOpenModule,
  });

  final ApiClient apiClient;
  final String userName;
  final ValueChanged<String> onOpenModule;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  bool _loading = true;
  bool _statsError = false;
  bool _queueError = false;
  bool _activityError = false;
  bool _emailError = false;
  bool _emailActionBusy = false;
  Map<String, dynamic>? _stats;
  List<Map<String, dynamic>> _queue = [];
  List<Map<String, dynamic>> _activities = [];
  List<Map<String, dynamic>> _emailChanges = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<Map<String, dynamic>?> _loadMap(String path) async {
    try {
      return await widget.apiClient.get(path, authenticated: true);
    } catch (_) {
      return null;
    }
  }

  List<Map<String, dynamic>> _readItems(dynamic value) {
    if (value is! List) return [];
    return value.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    final responses = await Future.wait([
      _loadMap('/admin/dashboard'),
      _loadMap('/admin/profiles/pending?status=Pending'),
      _loadMap('/admin/activities?take=6'),
      _loadMap('/admin/email-changes/pending'),
    ]);
    if (!mounted) return;
    setState(() {
      final statsResponse = responses[0];
      final queueResponse = responses[1];
      final activityResponse = responses[2];
      final emailResponse = responses[3];
      _statsError = statsResponse == null || statsResponse['success'] == false;
      _queueError = queueResponse == null || queueResponse['success'] == false;
      _activityError = activityResponse == null || activityResponse['success'] == false;
      _emailError = emailResponse == null || emailResponse['success'] == false;
      _stats = statsResponse?['data'] is Map
          ? Map<String, dynamic>.from(statsResponse!['data'] as Map)
          : null;
      // Oldest submissions first, matching AdminDashboardPage.xaml.cs's
      // items.OrderBy(p => p.CreatedAtUtc) before taking the first 5.
      final queueItems = _readItems(queueResponse?['data']);
      queueItems.sort((a, b) {
        final aDate = DateTime.tryParse(a['createdAtUtc']?.toString() ?? '') ?? DateTime(9999);
        final bDate = DateTime.tryParse(b['createdAtUtc']?.toString() ?? '') ?? DateTime(9999);
        return aDate.compareTo(bDate);
      });
      _queue = queueItems;
      _activities = _readItems(activityResponse?['data']);
      _emailChanges = _readItems(emailResponse?['data']);
      _loading = false;
    });
  }

  Future<void> _handleEmailChange(String userId, String action, {required String name, required String pendingEmail}) async {
    if (_emailActionBusy) return;

    // Mirrors AdminDashboardPage.xaml.cs's HandleEmailChangeActionAsync confirm dialog.
    final displayName = name.trim().isEmpty ? 'this member' : name.trim();
    final approve = action == 'approve';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(approve ? 'Approve' : 'Reject'),
        content: Text(
          approve
              ? 'Approve email change to $pendingEmail for $displayName?'
              : 'Reject the email change request for $displayName?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: Text(approve ? 'Approve' : 'Reject')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _emailActionBusy = true);
    try {
      await widget.apiClient.post(
        '/admin/email-changes/$userId/$action',
        body: const {},
        authenticated: true,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(action == 'approve' ? 'Email change approved.' : 'Email change rejected.')),
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyErrorMessage(error))),
      );
    } finally {
      if (mounted) setState(() => _emailActionBusy = false);
    }
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  String _timeAgo(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return 'Recently';
    final minutes = DateTime.now().toUtc().difference(date.toUtc()).inMinutes;
    if (minutes < 1) return 'Just now';
    if (minutes < 60) return '${minutes}m ago';
    final hours = minutes ~/ 60;
    if (hours < 24) return '${hours}h ago';
    final days = hours ~/ 24;
    if (days < 7) return '${days}d ago';
    return '${date.day}/${date.month}/${date.year}';
  }

  String _text(dynamic value, [String fallback = '—']) {
    final result = value?.toString().trim() ?? '';
    return result.isEmpty ? fallback : result;
  }

  // Mirrors AdminDashboardPage.xaml.cs's HumanizeAction: named mappings for
  // the common actions, falling back to splitting PascalCase into words.
  String _humanizeAction(String? action) {
    if (action == null || action.trim().isEmpty) return 'Activity';
    const named = {
      'LoginSucceeded': 'Signed in',
      'LoginFailed': 'Sign-in attempt failed',
      'ProfileApproved': 'Profile approved',
      'ProfileRejected': 'Profile rejected',
    };
    final mapped = named[action];
    if (mapped != null) return mapped;

    final buffer = StringBuffer();
    for (var i = 0; i < action.length; i++) {
      final c = action[i];
      final isUpper = c == c.toUpperCase() && c != c.toLowerCase();
      final prevIsUpper = i > 0 && action[i - 1] == action[i - 1].toUpperCase() && action[i - 1] != action[i - 1].toLowerCase();
      if (i > 0 && isUpper && !prevIsUpper) buffer.write(' ');
      buffer.write(i == 0 ? c.toUpperCase() : c.toLowerCase());
    }
    return buffer.toString();
  }

  int _number(String key) {
    final value = _stats?[key];
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return RefreshIndicator(
      color: AppPalette.maroon,
      backgroundColor: AppPalette.surface,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(width < 360 ? 16 : 20, 14, width < 360 ? 16 : 20, 36),
        children: [
          _buildWelcomeHeader(),
          const SizedBox(height: 22),
          _buildSectionHeading('At a glance', 'Your platform overview'),
          const SizedBox(height: 12),
          if (_statsError) _ErrorPanel(message: 'Dashboard statistics could not be loaded.', onRetry: _load) else _buildMetrics(),
          const SizedBox(height: 22),
          _buildSignupCard(),
          const SizedBox(height: 22),
          _buildReviewQueue(),
          const SizedBox(height: 22),
          _buildActivity(),
          if (_emailError || _emailChanges.isNotEmpty) ...[
            const SizedBox(height: 22),
            _buildEmailChanges(),
          ],
          const SizedBox(height: 8),
          Center(child: Text('VEDICVIVAH  •  ADMINISTRATION', style: TextStyle(fontFamily: 'sans-serif', fontSize: 9, letterSpacing: 1.8, fontWeight: FontWeight.w700, color: AppPalette.secondary.withValues(alpha: .7)))),
        ],
      ),
    );
  }

  Widget _buildWelcomeHeader() {
    final now = DateTime.now();
    const months = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
    final dateLabel = '${now.day.toString().padLeft(2, '0')} ${months[now.month - 1]} ${now.year}';
    final name = widget.userName.trim().isEmpty ? 'Admin' : widget.userName.trim();
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 18, 19),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppPalette.darkMaroon, AppPalette.maroon, Color(0xFF873B4F)]),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: AppPalette.darkMaroon.withValues(alpha: .18), blurRadius: 22, offset: const Offset(0, 10))],
      ),
      child: Stack(children: [
        Positioned(right: -22, top: -30, child: Container(width: 132, height: 132, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppPalette.champagne.withValues(alpha: .13), width: 1.2)))),
        Positioned(right: 5, top: -13, child: Icon(Icons.auto_awesome, size: 82, color: AppPalette.champagne.withValues(alpha: .10))),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: AppPalette.champagne.withValues(alpha: .13), borderRadius: BorderRadius.circular(30), border: Border.all(color: AppPalette.champagne.withValues(alpha: .24))),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 6, height: 6, decoration: const BoxDecoration(color: Color(0xFFE6C58D), shape: BoxShape.circle)),
                const SizedBox(width: 7),
                const Text('ADMIN CONSOLE', style: TextStyle(fontFamily: 'sans-serif', color: AppPalette.champagne, fontSize: 9, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
              ]),
            ),
            const Spacer(),
            Text(dateLabel, style: TextStyle(fontFamily: 'sans-serif', color: AppPalette.champagne.withValues(alpha: .78), fontSize: 10, letterSpacing: .7)),
          ]),
          const SizedBox(height: 22),
          Text(_greeting(), style: TextStyle(fontFamily: 'sans-serif', color: AppPalette.champagne.withValues(alpha: .82), fontSize: 12, fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppPalette.surface, fontSize: 27, height: 1.12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text('A clear view of what is happening across VedicVivah.', style: TextStyle(fontFamily: 'sans-serif', color: AppPalette.surface.withValues(alpha: .78), fontSize: 11, height: 1.5)),
          const SizedBox(height: 17),
          Container(height: 1, color: AppPalette.champagne.withValues(alpha: .22)),
          const SizedBox(height: 12),
          Row(children: [
            const Icon(Icons.shield_outlined, size: 14, color: AppPalette.champagne),
            const SizedBox(width: 7),
            Text('Trusted administration', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.surface.withValues(alpha: .85))),
            const Spacer(),
            const Icon(Icons.waves_rounded, size: 15, color: AppPalette.champagne),
          ]),
        ]),
      ]),
    );
  }

  Widget _buildSectionHeading(String title, String subtitle) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppPalette.ink, height: 1.2)),
      const SizedBox(height: 3),
      Text(subtitle, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary)),
    ],
  );

  Widget _buildMetrics() {
    if (_loading && _stats == null) return const _MetricSkeletonGrid();
    final metrics = [
      _MetricData(label: 'Total members', value: _number('totalMembers'), icon: Icons.groups_2_outlined, accent: AppPalette.maroon),
      _MetricData(label: 'Awaiting review', value: _number('pendingReviews'), icon: Icons.fact_check_outlined, accent: AppPalette.gold, attention: _number('pendingReviews') > 0),
      _MetricData(label: 'Approved profiles', value: _number('approvedProfiles'), icon: Icons.verified_outlined, accent: const Color(0xFF657D69)),
      _MetricData(label: 'Active mentors', value: _number('activeMentors'), icon: Icons.support_agent_outlined, accent: const Color(0xFF8A6D9E)),
    ];
    return LayoutBuilder(builder: (context, constraints) => GridView.builder(
      itemCount: metrics.length,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: constraints.maxWidth < 340 ? 1 : 2,
        crossAxisSpacing: 11,
        mainAxisSpacing: 11,
        mainAxisExtent: 116,
      ),
      itemBuilder: (context, index) => _MetricCard(data: metrics[index]),
    ));
  }

  Widget _buildSignupCard() {
    final raw = _stats?['signupsLast14Days'];
    final days = raw is List ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];
    final total = days.fold<int>(0, (sum, item) => sum + ((item['count'] as num?)?.toInt() ?? 0));
    final maxValue = days.fold<int>(1, (max, item) {
      final value = (item['count'] as num?)?.toInt() ?? 0;
      return value > max ? value : max;
    });
    return _SectionCard(
      title: 'New members',
      subtitle: 'Daily sign-ups · last 14 days',
      icon: Icons.trending_up_rounded,
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: AppPalette.champagne.withValues(alpha: .55), borderRadius: BorderRadius.circular(30)),
        child: Text('${total} total', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.darkMaroon, fontWeight: FontWeight.w700)),
      ),
      child: _statsError
        ? const _DashboardMessage(icon: Icons.info_outline, message: 'Signup data is unavailable.')
        : days.isEmpty
          ? const _DashboardMessage(icon: Icons.insert_chart_outlined, message: 'No signup history returned by the server.')
          : SizedBox(height: 139, child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: days.map((day) {
                final count = (day['count'] as num?)?.toInt() ?? 0;
                final double height = count == 0 ? 3.0 : (count / maxValue * 82).clamp(3.0, 82.0).toDouble();
                return Expanded(child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Text('${count}', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 8, color: AppPalette.secondary, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 5),
                    Expanded(child: Align(alignment: Alignment.bottomCenter, child: Container(
                      height: height,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [
                          count == 0 ? AppPalette.champagne : AppPalette.gold,
                          count == 0 ? AppPalette.champagne.withValues(alpha: .45) : AppPalette.maroon,
                        ]),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                      ),
                    ))),
                    const SizedBox(height: 7),
                    Text(_text(day['date']).length >= 10 ? _text(day['date']).substring(8, 10) : '', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 8, color: AppPalette.secondary)),
                  ]),
                ));
              }).toList(),
            )),
    );
  }

  Widget _buildReviewQueue() => _SectionCard(
    title: 'Profile review queue',
    subtitle: 'Member biodatas awaiting moderation',
    icon: Icons.fact_check_outlined,
    trailing: TextButton(onPressed: () => widget.onOpenModule('Profile Reviews'), style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: const Size(48, 36)), child: const Text('View all', style: TextStyle(fontSize: 11))),
    child: _queueError
      ? _InlineError(onRetry: _load)
      : _queue.isEmpty
        ? const _EmptyState(icon: Icons.task_alt_rounded, title: 'All caught up', subtitle: 'There are no profiles waiting for review.')
        : Column(children: _queue.take(5).toList().asMap().entries.map((entry) {
            final profile = entry.value;
            final fullName = '${_text(profile['firstName'], '')} ${_text(profile['lastName'], '')}'.trim();
            final details = [_text(profile['gender'], ''), _text(profile['profession'] ?? profile['education'], ''), _text(profile['cityName'], '')].where((part) => part.isNotEmpty).join(' · ');
            return _ReviewQueueTile(
              name: fullName.isEmpty ? 'Member profile' : fullName,
              details: details.isEmpty ? _timeAgo(profile['createdAtUtc']) : details,
              initial: fullName.isEmpty ? '?' : fullName.substring(0, 1).toUpperCase(),
              showDivider: entry.key != _queue.take(5).length - 1,
              onTap: () => widget.onOpenModule('Profile Reviews'),
            );
          }).toList()),
  );

  Widget _buildActivity() => _SectionCard(
    title: 'Recent activity',
    subtitle: 'Latest administrative actions',
    icon: Icons.history_rounded,
    trailing: TextButton(onPressed: () => widget.onOpenModule('Activity Log'), style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: const Size(48, 36)), child: const Text('View log', style: TextStyle(fontSize: 11))),
    child: _activityError
      ? _InlineError(onRetry: _load)
      : _activities.isEmpty
        ? const _EmptyState(icon: Icons.history_toggle_off_rounded, title: 'No recent activity', subtitle: 'New administrative actions will appear here.')
        : Column(children: _activities.take(6).toList().asMap().entries.map((entry) {
            final item = entry.value;
            final actor = _text(item['actorUserName'], '');
            final entity = _text(item['entityName'] ?? item['entityType'], '');
            return _ActivityTile(
              title: _humanizeAction(item['action']?.toString()),
              detail: [actor, entity].where((s) => s.isNotEmpty).join(' · '),
              time: _timeAgo(item['createdAtUtc']),
              showDivider: entry.key != _activities.take(6).length - 1,
            );
          }).toList()),
  );

  Widget _buildEmailChanges() => _SectionCard(
    title: 'Pending email changes',
    subtitle: 'Review requested account email updates',
    icon: Icons.mark_email_unread_outlined,
    child: _emailError
      ? _InlineError(onRetry: _load)
      : Column(children: _emailChanges.asMap().entries.map((entry) {
          final item = entry.value;
          final id = _text(item['userId'], '');
          final name = '${_text(item['firstName'], '')} ${_text(item['lastName'], '')}'.trim();
          return _EmailChangeTile(
            name: name.isEmpty ? _text(item['userName'], 'Member') : name,
            currentEmail: _text(item['currentEmail'], '(no email)'),
            pendingEmail: _text(item['pendingEmail']),
            busy: _emailActionBusy || id.isEmpty,
            showDivider: entry.key != _emailChanges.length - 1,
            onReject: () => _handleEmailChange(id, 'reject', name: name, pendingEmail: _text(item['pendingEmail'])),
            onApprove: () => _handleEmailChange(id, 'approve', name: name, pendingEmail: _text(item['pendingEmail'])),
          );
        }).toList()),
  );
}

class _MetricData {
  const _MetricData({required this.label, required this.value, required this.icon, required this.accent, this.attention = false});
  final String label;
  final int value;
  final IconData icon;
  final Color accent;
  final bool attention;
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.data});
  final _MetricData data;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: AppPalette.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: data.attention ? AppPalette.gold.withValues(alpha: .55) : AppPalette.border),
      boxShadow: [BoxShadow(color: AppPalette.ink.withValues(alpha: .035), blurRadius: 13, offset: const Offset(0, 5))],
    ),
    child: Row(children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(data.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 10, height: 1.3, color: AppPalette.secondary, fontWeight: FontWeight.w600)),
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(data.value.toString(), style: const TextStyle(fontSize: 29, height: 1, color: AppPalette.ink, fontWeight: FontWeight.w700, letterSpacing: -.8))),
      ])),
      const SizedBox(width: 8),
      Container(width: 39, height: 39, decoration: BoxDecoration(color: data.accent.withValues(alpha: .10), borderRadius: BorderRadius.circular(13)), child: Icon(data.icon, color: data.accent, size: 20)),
    ]),
  );
}

class _MetricSkeletonGrid extends StatelessWidget {
  const _MetricSkeletonGrid();
  @override
  Widget build(BuildContext context) => GridView.builder(
    itemCount: 4, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 11, mainAxisSpacing: 11, mainAxisExtent: 116),
    itemBuilder: (context, index) => Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppPalette.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Container(width: 78, height: 9, decoration: BoxDecoration(color: AppPalette.champagne.withValues(alpha: .7), borderRadius: BorderRadius.circular(8))),
        Container(width: 56, height: 25, decoration: BoxDecoration(color: AppPalette.champagne.withValues(alpha: .55), borderRadius: BorderRadius.circular(6))),
      ]),
    ),
  );
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.subtitle, required this.child, this.trailing, this.icon});
  final String title;
  final String subtitle;
  final Widget child;
  final Widget? trailing;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 17),
    decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(19), border: Border.all(color: AppPalette.border), boxShadow: [BoxShadow(color: AppPalette.ink.withValues(alpha: .025), blurRadius: 12, offset: const Offset(0, 4))]),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (icon != null) ...[
          Container(width: 34, height: 34, decoration: BoxDecoration(color: AppPalette.champagne.withValues(alpha: .45), borderRadius: BorderRadius.circular(11)), child: Icon(icon, size: 17, color: AppPalette.maroon)),
          const SizedBox(width: 10),
        ],
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppPalette.ink, height: 1.2)),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.secondary, height: 1.35)),
        ])),
        if (trailing != null) trailing!,
      ]),
      const SizedBox(height: 15),
      child,
    ]),
  );
}

class _ReviewQueueTile extends StatelessWidget {
  const _ReviewQueueTile({required this.name, required this.details, required this.initial, required this.showDivider, required this.onTap});
  final String name, details, initial;
  final bool showDivider;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Column(children: [
    Material(color: Colors.transparent, child: InkWell(
      onTap: onTap, borderRadius: BorderRadius.circular(12),
      child: Padding(padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2), child: Row(children: [
        Container(width: 42, height: 42, alignment: Alignment.center, decoration: BoxDecoration(color: AppPalette.champagne.withValues(alpha: .48), shape: BoxShape.circle, border: Border.all(color: AppPalette.gold.withValues(alpha: .25))), child: Text(initial, style: const TextStyle(color: AppPalette.maroon, fontSize: 16, fontWeight: FontWeight.w700))),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 12, fontWeight: FontWeight.w700, color: AppPalette.ink)),
          const SizedBox(height: 4),
          Text(details, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.secondary)),
        ])),
        const SizedBox(width: 5),
        const Icon(Icons.arrow_forward_ios_rounded, size: 13, color: AppPalette.gold),
      ])),
    )),
    if (showDivider) const Divider(height: 1, color: AppPalette.border, indent: 54),
  ]);
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.title, required this.detail, required this.time, required this.showDivider});
  final String title, detail, time;
  final bool showDivider;
  @override
  Widget build(BuildContext context) => Column(children: [
    Padding(padding: const EdgeInsets.symmetric(vertical: 11), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(width: 29, height: 29, decoration: BoxDecoration(color: AppPalette.champagne.withValues(alpha: .45), shape: BoxShape.circle), child: const Icon(Icons.bolt_rounded, size: 15, color: AppPalette.maroon)),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, fontWeight: FontWeight.w700, color: AppPalette.ink)),
        if (detail.isNotEmpty) ...[const SizedBox(height: 4), Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.secondary))],
      ])),
      const SizedBox(width: 8),
      Text(time, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 9, color: AppPalette.secondary)),
    ])),
    if (showDivider) const Divider(height: 1, color: AppPalette.border, indent: 39),
  ]);
}

class _EmailChangeTile extends StatelessWidget {
  const _EmailChangeTile({required this.name, required this.currentEmail, required this.pendingEmail, required this.busy, required this.showDivider, required this.onReject, required this.onApprove});
  final String name, currentEmail, pendingEmail;
  final bool busy, showDivider;
  final VoidCallback onReject, onApprove;
  @override
  Widget build(BuildContext context) => Column(children: [
    Padding(padding: const EdgeInsets.only(bottom: 15, top: 2), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(name, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 12, fontWeight: FontWeight.w700, color: AppPalette.ink)),
      const SizedBox(height: 8),
      Container(width: double.infinity, padding: const EdgeInsets.all(11), decoration: BoxDecoration(color: AppPalette.background, borderRadius: BorderRadius.circular(11)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(currentEmail, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.secondary)),
        const Padding(padding: EdgeInsets.symmetric(vertical: 4), child: Icon(Icons.south_rounded, size: 13, color: AppPalette.gold)),
        Text(pendingEmail, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.maroon, fontWeight: FontWeight.w700)),
      ])),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: OutlinedButton(onPressed: busy ? null : onReject, style: OutlinedButton.styleFrom(foregroundColor: AppPalette.maroon, side: const BorderSide(color: AppPalette.border), minimumSize: const Size(0, 42), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11))), child: const Text('Reject', style: TextStyle(fontFamily: 'sans-serif', fontSize: 11, fontWeight: FontWeight.w700)))),
        const SizedBox(width: 9),
        Expanded(child: ElevatedButton(onPressed: busy ? null : onApprove, style: ElevatedButton.styleFrom(backgroundColor: AppPalette.maroon, foregroundColor: AppPalette.surface, minimumSize: const Size(0, 42), elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11))), child: busy ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: AppPalette.surface)) : const Text('Approve', style: TextStyle(fontFamily: 'sans-serif', fontSize: 11, fontWeight: FontWeight.w700)))),
      ]),
    ])),
    if (showDivider) const Divider(height: 1, color: AppPalette.border),
    if (showDivider) const SizedBox(height: 13),
  ]);
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8), child: Column(children: [
    Container(width: 48, height: 48, decoration: BoxDecoration(color: AppPalette.champagne.withValues(alpha: .42), shape: BoxShape.circle), child: Icon(icon, size: 23, color: AppPalette.maroon)),
    const SizedBox(height: 10),
    Text(title, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 12, fontWeight: FontWeight.w700, color: AppPalette.ink)),
    const SizedBox(height: 4),
    Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.secondary, height: 1.4)),
  ]));
}

class _DashboardMessage extends StatelessWidget {
  const _DashboardMessage({required this.icon, required this.message});
  final IconData icon;
  final String message;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 15), child: Row(children: [
    Icon(icon, size: 17, color: AppPalette.secondary),
    const SizedBox(width: 9),
    Expanded(child: Text(message, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary))),
  ]));
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded, size: 17), label: const Text('Could not load. Retry', style: TextStyle(fontSize: 11))));
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(17), border: Border.all(color: AppPalette.error.withValues(alpha: .25))),
    child: Row(children: [
      Container(width: 36, height: 36, decoration: BoxDecoration(color: AppPalette.error.withValues(alpha: .08), borderRadius: BorderRadius.circular(11)), child: const Icon(Icons.cloud_off_outlined, color: AppPalette.error, size: 18)),
      const SizedBox(width: 10),
      Expanded(child: Text(message, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.ink))),
      TextButton(onPressed: onRetry, child: const Text('Retry', style: TextStyle(fontSize: 11))),
    ]),
  );
}

import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../profile/mentor_profile_screen.dart';

/// Mirrors MentorDashboardPage.xaml.cs / MentorDashboardViewModel.cs exactly:
/// GET /account for identity + mentor code, then three independent stat
/// loads (mentor/created-profiles, mentor/user-requests, mentor/shares/sent)
/// where a failure in one must not hide the others (LoadOrEmptyAsync in the
/// view model). Avatar mirrors MentorProfileAvatar.LoadAsync: GET /account,
/// then GET user-profile/photos, then GET user-profile/photos/{id}/content
/// for the primary (or first) photo, falling back to initials on failure.
class MentorDashboardScreen extends StatefulWidget {
  const MentorDashboardScreen({super.key, required this.apiClient, required this.onNavigate});
  final ApiClient apiClient;

  /// Mirrors NavigateToMembers/NavigateToRequests/NavigateToShared — index
  /// into the shell's bottom-nav items (0 Home, 1 Members, 2 Shared, 3 Requests).
  final ValueChanged<int> onNavigate;

  @override
  State<MentorDashboardScreen> createState() => MentorDashboardScreenState();
}

class MentorDashboardScreenState extends State<MentorDashboardScreen> {
  bool _loading = true;
  bool _error = false;

  String _mentorName = 'Mentor';
  String _mentorInitials = 'M';
  String _username = '';
  String _profileStatusText = 'Loading…';
  String _greeting = '';
  String _profileCompleteText = 'Profile incomplete';
  bool _showProfileBadge = false;
  String _mentorCode = '';
  bool _showMentorCode = false;
  String _copyLabel = 'Copy';

  String _totalMembers = '—';
  String _pendingMembers = '—';
  String _approvedMembers = '—';
  String _sharedProfiles = '—';

  Uint8List? _avatarBytes;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  String _buildGreeting(String? name) {
    final hour = DateTime.now().hour;
    final salutation = hour < 12 ? 'Good morning' : hour < 17 ? 'Good afternoon' : 'Good evening';
    return (name == null || name.trim().isEmpty) ? '$salutation.' : '$salutation, ${name.trim()}.';
  }

  /// Public so the shell's top-bar refresh button can reload this page
  /// without needing its own duplicate fetch logic.
  Future<void> refresh() => _initialize();

  Future<void> _initialize() async {
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final accountFuture = widget.apiClient.get('/account', authenticated: true);
      final statsFuture = _loadStats();
      final avatarFuture = _loadAvatar();

      final accountResponse = await accountFuture;
      final account = accountResponse['data'];
      if (account is Map) {
        final firstName = account['firstName']?.toString().trim() ?? '';
        final lastName = account['lastName']?.toString().trim() ?? '';
        final userName = account['userName']?.toString() ?? '';
        final name = [firstName, lastName].where((v) => v.isNotEmpty).join(' ');
        final displayName = name.isEmpty ? (userName.isEmpty ? 'Mentor' : userName) : name;
        final initials = displayName
            .split(' ')
            .where((p) => p.isNotEmpty)
            .take(2)
            .map((p) => p[0].toUpperCase())
            .join();
        final hasName = firstName.isNotEmpty;
        final mentorCode = account['mentorCode']?.toString() ?? '';

        setState(() {
          _mentorName = displayName;
          _mentorInitials = initials.isEmpty ? 'M' : initials;
          _username = '@$userName';
          _profileStatusText = (hasName || lastName.isNotEmpty) ? displayName : 'Your name is not set yet.';
          _profileCompleteText = hasName ? 'Profile complete' : 'Profile incomplete';
          _showProfileBadge = !hasName;
          _greeting = _buildGreeting(hasName ? firstName : displayName);
          _mentorCode = mentorCode;
          _showMentorCode = mentorCode.trim().isNotEmpty;
        });
      }
      await statsFuture;
      await avatarFuture;
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = true;
      });
    }
  }

  Future<List<Map<String, dynamic>>> _loadOrEmpty(String path) async {
    try {
      final response = await widget.apiClient.get(path, authenticated: true);
      final raw = response['data'];
      return raw is List ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];
    } catch (_) {
      // Each dashboard statistic is independent — one endpoint failure must
      // not prevent the others from loading, matching LoadOrEmptyAsync.
      return <Map<String, dynamic>>[];
    }
  }

  Future<void> _loadStats() async {
    final results = await Future.wait([
      _loadOrEmpty('mentor/created-profiles'),
      _loadOrEmpty('mentor/user-requests'),
      _loadOrEmpty('mentor/shares/sent'),
    ]);
    final members = results[0];
    final requests = results[1];
    final shares = results[2];

    final total = members.length;
    final pending = members.where((m) {
      final status = m['approvalStatus']?.toString();
      return status == 'Pending' || status == 'SubmittedForReview';
    }).length;
    final approved = members.where((m) => m['approvalStatus']?.toString() == 'Approved').length;

    if (!mounted) return;
    setState(() {
      _totalMembers = '$total';
      _pendingMembers = '$pending';
      _approvedMembers = '$approved';
      _sharedProfiles = '${shares.length}';
    });
  }

  Future<void> _loadAvatar() async {
    try {
      final photosResponse = await widget.apiClient.get('user-profile/photos', authenticated: true);
      final raw = photosResponse['data'];
      final photos = raw is List ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];
      if (photos.isEmpty) return;
      final primary = photos.firstWhere((p) => p['isPrimary'] == true, orElse: () => photos.first);
      final photoId = primary['id']?.toString();
      if (photoId == null) return;
      final bytes = await widget.apiClient.getBytes('user-profile/photos/$photoId/content', authenticated: true);
      if (bytes.isEmpty) return;
      if (!mounted) return;
      setState(() => _avatarBytes = bytes);
    } catch (_) {
      // Keep initials visible if the photo can't be loaded.
    }
  }

  Future<void> _copyMentorCode() async {
    if (_mentorCode.trim().isEmpty) return;
    await Clipboard.setData(ClipboardData(text: _mentorCode));
    setState(() => _copyLabel = 'Copied!');
    await Future<void>.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    setState(() => _copyLabel = 'Copy');
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: AppPalette.maroon));
    }
    if (_error) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_outlined, size: 38, color: AppPalette.error),
            const SizedBox(height: 12),
            const Text('Unable to load your dashboard.', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            OutlinedButton.icon(onPressed: _initialize, icon: const Icon(Icons.refresh), label: const Text('Try again')),
          ]),
        ),
      );
    }

    return RefreshIndicator(
      color: AppPalette.maroon,
      onRefresh: _initialize,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => MentorProfileScreen(apiClient: widget.apiClient),
            )).then((_) => _initialize()),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: const Color(0xFFE8C98A),
                  foregroundColor: const Color(0xFF4D1023),
                  backgroundImage: _avatarBytes == null ? null : MemoryImage(_avatarBytes!),
                  child: _avatarBytes == null ? Text(_mentorInitials) : null,
                ),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_greeting, style: Theme.of(context).textTheme.headlineSmall),
                  Text(_username, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.secondary)),
                ])),
                const Icon(Icons.chevron_right, color: AppPalette.secondary),
              ]),
            ),
          ),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: Text(
                _profileStatusText,
                style: const TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.secondary),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _showProfileBadge ? const Color(0xFFFDF3F4) : const Color(0xFFEDF7EF),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                _profileCompleteText,
                style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, fontWeight: FontWeight.w700, color: _showProfileBadge ? const Color(0xFF8B3240) : const Color(0xFF2D6A3F)),
              ),
            ),
          ]),
          if (_showMentorCode) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(color: const Color(0xFFF5EDE8), borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                const Text('MENTOR CODE', style: TextStyle(fontFamily: 'sans-serif', fontSize: 9, letterSpacing: 1.4, color: AppPalette.gold, fontWeight: FontWeight.w700)),
                const SizedBox(width: 10),
                Expanded(child: Text(_mentorCode, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
                TextButton(onPressed: _copyMentorCode, child: Text(_copyLabel)),
              ]),
            ),
          ],
          const SizedBox(height: 18),
          GridView.count(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.6,
            children: [
              _StatCard(label: 'Total members', value: _totalMembers, onTap: () => widget.onNavigate(1)),
              _StatCard(label: 'Pending', value: _pendingMembers, onTap: () => widget.onNavigate(1)),
              _StatCard(label: 'Approved', value: _approvedMembers, onTap: () => widget.onNavigate(1)),
              _StatCard(label: 'Shared profiles', value: _sharedProfiles, onTap: () => widget.onNavigate(2)),
            ],
          ),
          const SizedBox(height: 18),
          const Text('QUICK ACCESS', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, letterSpacing: 1.8, color: AppPalette.gold, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          _QuickAction(icon: Icons.groups_outlined, label: 'My Members', onTap: () => widget.onNavigate(1)),
          _QuickAction(icon: Icons.inbox_outlined, label: 'Mentor Requests', onTap: () => widget.onNavigate(3)),
          _QuickAction(icon: Icons.share_outlined, label: 'Shared Profiles', onTap: () => widget.onNavigate(2)),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value, required this.onTap});
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: AppPalette.border)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: AppPalette.ink)),
              Text(label, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary)),
            ]),
          ),
        ),
      );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 8),
        color: AppPalette.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: AppPalette.border)),
        child: ListTile(
          leading: Icon(icon, color: AppPalette.gold),
          title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          trailing: const Icon(Icons.chevron_right, color: AppPalette.secondary),
          onTap: onTap,
        ),
      );
}

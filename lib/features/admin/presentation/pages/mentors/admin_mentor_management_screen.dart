import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../../../core/widgets/premium_select_field.dart';
import '../../../data/models/admin_member.dart';
import '../../../data/models/admin_mentor_models.dart';
import 'admin_mentor_form_sheet.dart';
import '../../../../../core/errors/friendly_error_message.dart';

/// Mirrors AdminMentorsPage.xaml.cs / AdminMentorService.GetMentorsPagedAsync
/// (AdminManagementServices.cs): GET /admin/users?page=&pageSize=25&role=Mentor
/// with server-side search/isActive filter and infinite-scroll pagination.
///
/// Known MAUI inconsistency, preserved rather than silently fixed (per
/// instructions to flag rather than "fix" MAUI behavior): the "Total"
/// summary count comes from the server's TotalCount for the current
/// filter, but "Active"/"Inactive" are computed only from mentors loaded
/// so far on the client (UpdateSummary() in AdminMentorsPage.xaml.cs)) —
/// so Active + Inactive will not sum to Total until every page has been
/// loaded. This screen reproduces that exact behavior.
class AdminMentorManagementScreen extends StatefulWidget {
  const AdminMentorManagementScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<AdminMentorManagementScreen> createState() => _AdminMentorManagementScreenState();
}

class _AdminMentorManagementScreenState extends State<AdminMentorManagementScreen> {
  static const _pageSize = 25;

  final TextEditingController _searchController = TextEditingController();
  Timer? _searchTimer;
  final Set<String> _busyMentorActionIds = {};
  String _status = 'All statuses';
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  String? _loadMoreError;
  int _page = 1;
  int _totalPages = 1;
  int _totalCount = 0;
  final List<AdminMember> _mentors = [];
  final Set<String> _loadedIds = {};

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _load(1);
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 350), () => _load(1));
  }

  bool? get _activeFilter => _status == 'Active' ? true : _status == 'Inactive' ? false : null;

  Future<void> _load(int page, {bool append = false}) async {
    setState(() {
      if (append) {
        _loadingMore = true;
        _loadMoreError = null;
      } else {
        _loading = true;
        _error = null;
      }
    });
    try {
      final search = _searchController.text.trim();
      final query = <String, String>{'page': '$page', 'pageSize': '$_pageSize', 'role': 'Mentor'};
      if (search.isNotEmpty) query['search'] = search;
      if (_activeFilter != null) query['isActive'] = _activeFilter.toString();
      final response = await widget.apiClient.get('/admin/users?${Uri(queryParameters: query).query}', authenticated: true);
      final data = response['data'];
      if (data is! Map) throw const FormatException('Unable to load mentors.');
      final rawItems = data['items'];
      final items = rawItems is List
          ? rawItems.whereType<Map>().map((item) => AdminMember.fromJson(Map<String, dynamic>.from(item))).toList()
          : <AdminMember>[];
      if (!mounted) return;
      setState(() {
        if (!append) {
          _mentors.clear();
          _loadedIds.clear();
        }
        for (final mentor in items) {
          if (_loadedIds.add(mentor.userId)) _mentors.add(mentor);
        }
        _page = (data['page'] as num?)?.toInt() ?? page;
        _totalPages = ((data['totalPages'] as num?)?.toInt() ?? 1).clamp(1, 1 << 30);
        _totalCount = ((data['totalCount'] as num?)?.toInt() ?? 0).clamp(0, 1 << 30);
        _loading = false;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (append) {
          _loadMoreError = friendlyErrorMessage(error);
          _loadingMore = false;
        } else {
          _error = friendlyErrorMessage(error);
          _loading = false;
        }
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || _page >= _totalPages) return;
    await _load(_page + 1, append: true);
  }

  Future<void> _openForm([AdminMember? mentor]) async {
    final message = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppPalette.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => AdminMentorFormSheet(apiClient: widget.apiClient, mentor: mentor),
    );
    if (!mounted || message == null) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Mentors'),
        content: Text(message),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
      ),
    );
    _load(1);
  }

  Future<void> _openProfile(AdminMember mentor) async {
    AdminMentorLocation? location;
    try {
      final response = await widget.apiClient.get('/admin/mentors/${mentor.userId}/location', authenticated: true);
      if (response['data'] is Map) {
        location = AdminMentorLocation.fromJson(Map<String, dynamic>.from(response['data'] as Map));
      }
    } catch (_) {
      // Location is optional in the profile view; keep the rest available.
    }
    if (!mounted) return;
    final shouldEdit = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppPalette.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => AdminMentorProfileSheet(mentor: mentor, location: location),
    );
    if (shouldEdit == true && mounted) _openForm(mentor);
  }

  Future<void> _openMembers(AdminMember mentor) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppPalette.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => AdminMentorMembersSheet(apiClient: widget.apiClient, mentor: mentor),
    );
    if (mounted) _load(1);
  }

  Future<void> _toggleActive(AdminMember mentor) async {
    if (_busyMentorActionIds.contains(mentor.userId)) return;
    final nextActive = !mentor.isActive;
    final verb = nextActive ? 'activate' : 'deactivate';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm status change'),
        content: Text('Are you sure you want to $verb ${mentor.displayName}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Continue')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _busyMentorActionIds.add(mentor.userId);
    try {
      // Matches MAUI's ToggleActiveAsync: no location fields are sent here.
      await widget.apiClient.put(
        '/admin/mentors/${mentor.userId}',
        body: {
          'firstName': mentor.firstName ?? '',
          'lastName': mentor.lastName ?? '',
          'mobileNumber': mentor.mobileNumber,
          'email': mentor.email ?? '',
          'isActive': nextActive,
        },
        authenticated: true,
      );
      if (!mounted) return;
      await _load(1);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Mentors'),
          content: Text('${mentor.displayName} is now ${nextActive ? 'active' : 'inactive'}.'),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
        ),
      );
    } catch (error) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Mentors'),
          content: Text(friendlyErrorMessage(error)),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
        ),
      );
    } finally {
      _busyMentorActionIds.remove(mentor.userId);
    }
  }

  Future<void> _deleteMentor(AdminMember mentor) async {
    if (_busyMentorActionIds.contains(mentor.userId)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete mentor'),
        content: Text('Delete ${mentor.displayName}? The account will be deactivated and retained as a soft-deleted record.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppPalette.error),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _busyMentorActionIds.add(mentor.userId);
    try {
      await widget.apiClient.delete('/admin/mentors/${mentor.userId}', authenticated: true);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Mentors'),
          content: Text('${mentor.displayName} was deleted successfully.'),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
        ),
      );
      if (mounted) await _load(1);
    } catch (error) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Mentors'),
          content: Text(friendlyErrorMessage(error)),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
        ),
      );
    } finally {
      _busyMentorActionIds.remove(mentor.userId);
    }
  }

  String _date(DateTime? value) {
    if (value == null) return 'Date unavailable';
    final date = value.toLocal();
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${date.day.toString().padLeft(2, '0')} ${months[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final activeLoaded = _mentors.where((m) => m.isActive && !m.isDeleted).length;
    final inactiveLoaded = _mentors.length - activeLoaded;

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.pixels >= notification.metrics.maxScrollExtent - 200) _loadMore();
        return false;
      },
      child: RefreshIndicator(
        color: AppPalette.maroon,
        onRefresh: () => _load(1),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          children: [
            const Text('Create mentor accounts and manage their assigned members.', style: TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.secondary)),
            const SizedBox(height: 15),
            Row(children: [
              Expanded(child: _MentorMetric(label: 'Total mentors', value: _totalCount)),
              const SizedBox(width: 8),
              Expanded(child: _MentorMetric(label: 'Active (loaded)', value: activeLoaded)),
              const SizedBox(width: 8),
              Expanded(child: _MentorMetric(label: 'Inactive (loaded)', value: inactiveLoaded)),
            ]),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.person_add_alt_1), label: const Text('Add Mentor')),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search name, username, email or mobile',
                prefixIcon: const Icon(Icons.search, color: AppPalette.secondary),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(onPressed: () => _searchController.clear(), icon: const Icon(Icons.close)),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: PremiumSelectField<String>(
                label: 'Status',
                value: _status,
                options: const [
                  PremiumSelectOption(value: 'All statuses', label: 'All statuses'),
                  PremiumSelectOption(value: 'Active', label: 'Active'),
                  PremiumSelectOption(value: 'Inactive', label: 'Inactive'),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _status = value);
                  _load(1);
                },
              ),
            ),
            const SizedBox(height: 12),
            if (_loading && _mentors.isEmpty)
              const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator(color: AppPalette.maroon))),
            if (!_loading && _error != null)
              _MentorStateCard(title: 'Could not load mentors', message: _error!, action: TextButton.icon(onPressed: () => _load(1), icon: const Icon(Icons.refresh), label: const Text('Retry'))),
            if (!_loading && _error == null && _mentors.isEmpty)
              _MentorStateCard(title: 'No mentors yet', message: 'Tap + to add the first mentor.'),
            if (_mentors.isNotEmpty) ...[
              Text('$_totalCount mentors', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              ..._mentors.map((mentor) => _MentorCard(
                    key: ValueKey(mentor.userId),
                    mentor: mentor,
                    date: _date(mentor.createdAtUtc),
                    onView: () => _openProfile(mentor),
                    onMembers: () => _openMembers(mentor),
                    onToggle: () => _toggleActive(mentor),
                    onDelete: () => _deleteMentor(mentor),
                  )),
              if (_loadingMore) const Padding(padding: EdgeInsets.all(14), child: Center(child: CircularProgressIndicator(color: AppPalette.maroon))),
              if (_loadMoreError != null)
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(children: [
                    Text(_loadMoreError!, style: const TextStyle(color: AppPalette.error, fontSize: 12)),
                    TextButton(onPressed: _loadMore, child: const Text('Retry')),
                  ]),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MentorMetric extends StatelessWidget {
  const _MentorMetric({required this.label, required this.value});
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(13), border: Border.all(color: AppPalette.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value.toString(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppPalette.ink)),
          Text(label, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.secondary)),
        ]),
      );
}

class _MentorCard extends StatelessWidget {
  const _MentorCard({super.key, required this.mentor, required this.date, required this.onView, required this.onMembers, required this.onToggle, required this.onDelete});
  final AdminMember mentor;
  final String date;
  final VoidCallback onView;
  final VoidCallback onMembers;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final active = mentor.isActive && !mentor.isDeleted;
    final color = active ? const Color(0xFF287A55) : AppPalette.error;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppPalette.border),
        boxShadow: [BoxShadow(color: AppPalette.darkMaroon.withValues(alpha: .05), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppPalette.champagne, AppPalette.gold]),
            ),
            child: CircleAvatar(
              radius: 20,
              backgroundColor: AppPalette.surface,
              foregroundColor: AppPalette.maroon,
              child: Text(mentor.displayName.isEmpty ? 'M' : mentor.displayName[0].toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(mentor.displayName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text('@${mentor.userName}  ·  Joined $date', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary), maxLines: 1, overflow: TextOverflow.ellipsis),
          ])),
          Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: color.withValues(alpha: .1), borderRadius: BorderRadius.circular(20)), child: Text(active ? 'Active' : 'Inactive', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: color, fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 10),
        Text('Email: ${mentor.email ?? '—'}', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary)),
        Text('Mobile: ${mentor.mobileNumber}', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary)),
        Text(mentor.mentorCode == null || mentor.mentorCode!.trim().isEmpty ? 'Referral code: —' : 'Referral code: ${mentor.mentorCode}', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary)),
        const Divider(height: 18, color: AppPalette.border),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _MentorActionChip(onTap: onView, icon: Icons.visibility_outlined, label: 'Profile', color: const Color(0xFF2E6F9E)),
          _MentorActionChip(onTap: onMembers, icon: Icons.groups_outlined, label: 'Members', color: AppPalette.gold),
          _MentorActionChip(
            onTap: onToggle,
            icon: active ? Icons.pause_circle_outline : Icons.play_circle_outline,
            label: active ? 'Deactivate' : 'Activate',
            color: active ? const Color(0xFF0E7C86) : const Color(0xFF287A55),
          ),
          _MentorActionChip(onTap: onDelete, icon: Icons.delete_outline, label: 'Delete', color: AppPalette.error),
        ]),
      ]),
    );
  }
}

class _MentorActionChip extends StatelessWidget {
  const _MentorActionChip({required this.onTap, required this.icon, required this.label, required this.color});
  final VoidCallback? onTap;
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    final tone = disabled ? AppPalette.secondary : color;
    return Material(
      color: tone.withValues(alpha: disabled ? .06 : .12),
      borderRadius: BorderRadius.circular(30),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        splashColor: tone.withValues(alpha: .2),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 15, color: tone),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontFamily: 'sans-serif', fontSize: 12, fontWeight: FontWeight.w700, color: tone)),
          ]),
        ),
      ),
    );
  }
}

class AdminMentorProfileSheet extends StatelessWidget {
  const AdminMentorProfileSheet({super.key, required this.mentor, required this.location});
  final AdminMember mentor;
  final AdminMentorLocation? location;

  @override
  Widget build(BuildContext context) {
    final active = mentor.isActive && !mentor.isDeleted;
    final joined = mentor.createdAtUtc == null ? '—' : '${mentor.createdAtUtc!.day.toString().padLeft(2, '0')}/${mentor.createdAtUtc!.month.toString().padLeft(2, '0')}/${mentor.createdAtUtc!.year}';
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: AppPalette.border, borderRadius: BorderRadius.circular(5)))),
          const SizedBox(height: 18),
          Row(children: [
            CircleAvatar(radius: 25, backgroundColor: AppPalette.champagne, foregroundColor: AppPalette.maroon, child: Text(mentor.displayName.isEmpty ? 'M' : mentor.displayName[0].toUpperCase())),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(mentor.displayName, style: Theme.of(context).textTheme.titleLarge),
              Text('@${mentor.userName}', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary)),
            ])),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: active ? const Color(0xFF2D6A3F) : const Color(0xFF8B3240), borderRadius: BorderRadius.circular(8)),
              child: Text(active ? '● Active' : '● Inactive', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: 18),
          _MentorProfileLine(label: 'Email', value: mentor.email ?? '—'),
          _MentorProfileLine(label: 'Mobile', value: mentor.mobileNumber),
          _MentorProfileLine(label: 'Role', value: mentor.roleName),
          _MentorProfileLine(label: 'Status', value: active ? 'Active' : 'Inactive'),
          _MentorProfileLine(label: 'Joined', value: joined),
          _MentorProfileLine(label: 'Referral code', value: mentor.mentorCode == null || mentor.mentorCode!.trim().isEmpty ? '—' : mentor.mentorCode!),
          _MentorProfileLine(label: 'City', value: location?.cityName ?? '—'),
          _MentorProfileLine(label: 'Mobile verified', value: mentor.isMobileVerified ? 'Yes' : 'No'),
          _MentorProfileLine(label: 'Email verified', value: mentor.isEmailVerified ? 'Yes' : 'No'),
          const SizedBox(height: 14),
          SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => Navigator.pop(context, true), icon: const Icon(Icons.edit_outlined), label: const Text('Edit Mentor'))),
        ]),
      ),
    );
  }
}

class _MentorProfileLine extends StatelessWidget {
  const _MentorProfileLine({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Expanded(child: Text(label, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary))),
          Expanded(child: Text(value, textAlign: TextAlign.right, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.ink, fontWeight: FontWeight.w600))),
        ]),
      );
}

class AdminMentorMembersSheet extends StatefulWidget {
  const AdminMentorMembersSheet({super.key, required this.apiClient, required this.mentor});
  final ApiClient apiClient;
  final AdminMember mentor;

  @override
  State<AdminMentorMembersSheet> createState() => _AdminMentorMembersSheetState();
}

class _AdminMentorMembersSheetState extends State<AdminMentorMembersSheet> {
  bool _loading = true;
  String? _error;
  bool _busy = false;
  List<AdminAssignedMember> _members = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await widget.apiClient.get('/admin/mentors/${widget.mentor.userId}/members', authenticated: true);
      final raw = response['data'];
      final members = raw is List
          ? raw.whereType<Map>().map((item) => AdminAssignedMember.fromJson(Map<String, dynamic>.from(item))).toList()
          : <AdminAssignedMember>[];
      if (!mounted) return;
      setState(() {
        _members = members;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(error);
        _loading = false;
      });
    }
  }

  String _date(DateTime? value) {
    if (value == null) return 'Date unavailable';
    final date = value.toLocal();
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Future<void> _remove(AdminAssignedMember member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove member assignment?'),
        content: Text('Remove ${member.displayName} from ${widget.mentor.displayName}? The account and other mentor assignments will remain unchanged.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Remove assignment')),
        ],
      ),
    );
    if (confirmed != true || _busy || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await widget.apiClient.delete('/admin/user-mentor-assignments/${member.userId}/${widget.mentor.userId}', authenticated: true);
      if (!mounted) return;
      setState(() => _members.removeWhere((item) => item.userId == member.userId));
      messenger.showSnackBar(const SnackBar(content: Text('Member removed from this mentor. Other assignments were not changed.')));
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: FractionallySizedBox(
          heightFactor: .88,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: AppPalette.border, borderRadius: BorderRadius.circular(5)))),
              const SizedBox(height: 16),
              Text('Assigned members', style: Theme.of(context).textTheme.titleLarge),
              Text(widget.mentor.displayName, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary)),
              const SizedBox(height: 12),
              if (_loading) const Expanded(child: Center(child: CircularProgressIndicator(color: AppPalette.maroon))),
              if (!_loading && _error != null)
                Expanded(child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error!, textAlign: TextAlign.center),
                  TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Retry')),
                ]))),
              if (!_loading && _error == null && _members.isEmpty)
                Expanded(child: Center(child: Text('No members are assigned to ${widget.mentor.displayName} yet.'))),
              if (!_loading && _error == null && _members.isNotEmpty)
                Expanded(child: ListView.separated(
                  itemCount: _members.length,
                  separatorBuilder: (_, __) => const Divider(height: 1, color: AppPalette.border),
                  itemBuilder: (context, index) {
                    final member = _members[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(backgroundColor: AppPalette.champagne, foregroundColor: AppPalette.maroon, child: Text(member.displayName.isEmpty ? '?' : member.displayName[0].toUpperCase())),
                      title: Text(member.displayName.isEmpty ? member.userName : member.displayName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      subtitle: Text('${member.mobileNumber} · ${member.isActive ? 'Active' : 'Inactive'} · ${_date(member.assignedAtUtc)}', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.secondary)),
                      trailing: IconButton(
                        onPressed: _busy ? null : () => _remove(member),
                        icon: const Icon(Icons.person_remove_outlined, color: AppPalette.error),
                        tooltip: 'Remove assignment',
                      ),
                    );
                  },
                )),
            ]),
          ),
        ),
      );
}

class _MentorStateCard extends StatelessWidget {
  const _MentorStateCard({required this.title, required this.message, this.action});
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppPalette.border)),
        child: Column(children: [
          const Icon(Icons.support_agent_outlined, size: 30, color: AppPalette.gold),
          const SizedBox(height: 9),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.secondary)),
          if (action != null) action!,
        ]),
      );
}

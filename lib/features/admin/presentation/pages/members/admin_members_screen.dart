import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../../../../app/theme/app_icons.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../../../core/widgets/premium_select_field.dart';
import '../../../data/models/admin_member.dart';
import '../../../data/models/admin_profile_review_models.dart';
import '../../widgets/admin_motion.dart';
import '../pending_requests/profile_review_detail_screen.dart';
import '../../../../../core/errors/friendly_error_message.dart';

class AdminMembersScreen extends StatefulWidget {
  const AdminMembersScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<AdminMembersScreen> createState() => _AdminMembersScreenState();
}

class _AdminMembersScreenState extends State<AdminMembersScreen> {
  static const _pageSize = 10;
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchTimer;
  String _search = '';
  String _role = 'All';
  String _status = 'All';
  String _gender = 'All';
  String _completion = 'All';
  int _page = 1;
  final Set<String> _busyMemberActionIds = {};
  int _totalCount = 0;
  int _userCount = 0;
  int _mentorCount = 0;
  int _adminCount = 0;
  bool _loading = true;
  String? _error;
  List<AdminMember> _members = [];
  Map<String, Uint8List> _avatars = {};
  List<Map<String, String>> _mentors = [];
  bool _mentorsLoaded = false;

  int get _totalPages => _totalCount == 0 ? 1 : (_totalCount / _pageSize).ceil();

  @override
  void initState() {
    super.initState();
    _load();
    _loadRoleCounts();
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRoleCounts() async {
    Future<int> fetchCount(String role) async {
      try {
        final response = await widget.apiClient.get(
          '/admin/users?role=$role&page=1&pageSize=1',
          authenticated: true,
        );
        final data = response['data'];
        return data is Map ? (data['totalCount'] as num?)?.toInt() ?? 0 : 0;
      } catch (error) {
        // Swallowing this used to hide the real cause behind a silent "0" on
        // the KPI cards - surface it so a failure here is actually visible.
        debugPrint('Role count fetch failed for role=$role: $error');
        return 0;
      }
    }

    final counts = await Future.wait([
      fetchCount('User'),
      fetchCount('Mentor'),
      fetchCount('Admin'),
    ]);
    if (!mounted) return;
    setState(() {
      _userCount = counts[0];
      _mentorCount = counts[1];
      _adminCount = counts[2];
    });
  }

  void _selectRoleCard(String role) {
    _searchTimer?.cancel();
    setState(() {
      _role = _role == role ? 'All' : role;
      _page = 1;
    });
    _load();
  }

  Widget _roleCountCard({
    required String title,
    required int count,
    required String role,
    required IconData icon,
    required Color color,
  }) {
    final selected = _role == role;
    return Material(
      color: selected ? color.withValues(alpha: .12) : AppPalette.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: () => _selectRoleCard(role),
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? color : AppPalette.border, width: selected ? 1.6 : 1),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, size: 19, color: color),
              const Spacer(),
              if (selected) Icon(Icons.check_circle, size: 16, color: color),
            ]),
            const SizedBox(height: 9),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Text(count.toString(), key: ValueKey('$role-$count'), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: AppPalette.ink)),
            ),
            const SizedBox(height: 2),
            Text(title, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, fontWeight: FontWeight.w600, color: AppPalette.secondary)),
          ]),
        ),
      ),
    );
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final query = <String, String>{
      'page': '$_page',
      'pageSize': '$_pageSize',
    };
    if (_search.trim().isNotEmpty) query['search'] = _search.trim();
    if (_role != 'All') query['role'] = _role;
    if (_gender != 'All') query['gender'] = _gender;
    if (_status != 'All') query['isActive'] = (_status == 'Active').toString();
    if (_completion != 'All') query['isProfileComplete'] = (_completion == 'Complete').toString();

    try {
      final response = await widget.apiClient.get(
        '/admin/users?${Uri(queryParameters: query).query}',
        authenticated: true,
      );
      final data = response['data'];
      if (data is! Map) throw const FormatException('The member list response was not in the expected format.');
      final rawItems = data['items'];
      final items = rawItems is List
          ? rawItems.whereType<Map>().map((item) => AdminMember.fromJson(Map<String, dynamic>.from(item))).toList()
          : <AdminMember>[];
      if (!mounted) return;
      setState(() {
        _members = items;
        _totalCount = (data['totalCount'] as num?)?.toInt() ?? 0;
        _avatars = {};
        _loading = false;
      });
      _loadAvatars(items);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(error);
        _loading = false;
      });
    }
  }

  Future<void> _loadAvatars(List<AdminMember> members) async {
    final results = await Future.wait(members.map((member) async {
      try {
        final bytes = await widget.apiClient.getBytes(
          '/admin/users/${member.userId}/primary-photo',
          authenticated: true,
        );
        return MapEntry<String, Uint8List>(member.userId, bytes);
      } catch (_) {
        return null;
      }
    }));
    if (!mounted) return;
    setState(() {
      _avatars = {
        for (final item in results)
          if (item != null) item.key: item.value,
      };
    });
  }

  void _onSearch(String value) {
    setState(() => _search = value);
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      setState(() => _page = 1);
      _load();
    });
  }

  void _changeFilter(String kind, String value) {
    setState(() {
      _page = 1;
      switch (kind) {
        case 'role': _role = value; break;
        case 'status': _status = value; break;
        case 'gender': _gender = value; break;
        case 'completion': _completion = value; break;
      }
    });
    _load();
  }

  bool get _hasFilters =>
      _search.trim().isNotEmpty || _role != 'All' || _status != 'All' || _gender != 'All' || _completion != 'All';

  void _clearFilters() {
    _searchTimer?.cancel();
    _searchController.clear();
    setState(() {
      _search = '';
      _role = 'All';
      _status = 'All';
      _gender = 'All';
      _completion = 'All';
      _page = 1;
    });
    _load();
  }

  Future<void> _openProfile(AdminMember member) async {
    final profileId = member.profileId;
    if (profileId == null || profileId.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This user does not have a profile yet.')));
      return;
    }
    final profile = AdminQueueProfile(
      id: profileId,
      userId: member.userId,
      userName: member.userName,
      firstName: member.firstName ?? '',
      lastName: member.lastName,
      email: member.email,
      gender: member.gender ?? '',
      dateOfBirth: member.dateOfBirth,
      profession: member.profession,
      education: member.education,
      cityName: member.cityName,
      approvalStatus: member.approvalStatus ?? 'Pending',
      createdAtUtc: member.createdAtUtc,
    );
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ProfileReviewDetailScreen(
          apiClient: widget.apiClient,
          profile: profile,
          allowReviewActions: false,
          title: 'Member profile',
        ),
      ),
    );
  }

  Future<void> _changeActiveState(AdminMember member) async {
    if (_busyMemberActionIds.contains(member.userId)) return;
    final action = member.isActive ? 'deactivate' : 'activate';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(member.isActive ? 'Deactivate account?' : 'Activate account?'),
        content: Text(member.isActive
            ? 'The member will no longer be able to use their account until it is activated again.'
            : 'This member will be able to sign in again after activation.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(member.isActive ? 'Deactivate' : 'Activate')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _busyMemberActionIds.add(member.userId);
    try {
      await widget.apiClient.put('/admin/users/${member.userId}/$action', body: const {}, authenticated: true);
      if (!mounted) return;
      setState(() {
        _members = _members.map((item) => item.userId == member.userId
            ? AdminMember.fromJson({
                'userId': item.userId,
                'userName': item.userName,
                'mobileNumber': item.mobileNumber,
                'email': item.email,
                'roleName': item.roleName,
                'isMobileVerified': item.isMobileVerified,
                'isEmailVerified': item.isEmailVerified,
                'isActive': action == 'activate',
                'isDeleted': item.isDeleted,
                'createdAtUtc': item.createdAtUtc?.toIso8601String(),
                'profileId': item.profileId,
                'firstName': item.firstName,
                'lastName': item.lastName,
                'gender': item.gender,
                'profession': item.profession,
                'education': item.education,
                'approvalStatus': item.approvalStatus,
                'visibilityStatus': item.visibilityStatus,
                'isProfileComplete': item.isProfileComplete,
                'dateOfBirth': item.dateOfBirth?.toIso8601String(),
                'cityName': item.cityName,
                'religionName': item.religionName,
                'mentorName': item.mentorName,
                'mentorUserId': item.mentorUserId,
              })
            : item).toList();
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(action == 'activate' ? 'Member activated.' : 'Member deactivated.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error))));
    } finally {
      _busyMemberActionIds.remove(member.userId);
    }
  }

  // Mirrors AdminUsersPage.xaml.cs's ToggleMemberVisibilityAsync — admin-only
  // visibility control, PUT /admin/profiles/{userId}/visibility { status }.
  // The backend refuses to turn visibility on for a profile that isn't
  // Approved yet (SetVisibilityAsync throws "Only approved profiles can be
  // made visible."). Disable the button for that case instead of letting the
  // admin tap it and see nothing happen beyond an easy-to-miss error toast.
  bool _canToggleVisibility(AdminMember member) {
    if (member.profileId == null) return false;
    final isVisible = (member.visibilityStatus ?? '').toLowerCase() == 'visible';
    if (isVisible) return true;
    return (member.approvalStatus ?? '').toLowerCase() == 'approved';
  }

  Future<void> _toggleVisibility(AdminMember member) async {
    if (_busyMemberActionIds.contains(member.userId)) return;
    final isVisible = (member.visibilityStatus ?? '').toLowerCase() == 'visible';
    final nextStatus = isVisible ? 'Hidden' : 'Visible';
    final action = isVisible ? 'Visibility Off' : 'Visibility On';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(action),
        content: Text("Turn $action for ${member.displayName}'s profile?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(action)),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _busyMemberActionIds.add(member.userId);
    try {
      await widget.apiClient.put(
        '/admin/profiles/${member.userId}/visibility',
        body: {'status': nextStatus},
        authenticated: true,
      );
      if (!mounted) return;
      setState(() {
        _members = _members.map((item) => item.userId == member.userId
            ? _copyWithVisibility(item, nextStatus)
            : item).toList();
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Profile is now $nextStatus.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error))));
    } finally {
      _busyMemberActionIds.remove(member.userId);
    }
  }

  // Mirrors AdminUsersPage.xaml.cs's DeleteMemberAsync — destructive,
  // DELETE /admin/users/{userId}.
  Future<void> _deleteMember(AdminMember member) async {
    if (_busyMemberActionIds.contains(member.userId)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete User'),
        content: Text('Delete ${member.displayName}? The account will be deactivated and retained as a soft-deleted record.'),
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
    _busyMemberActionIds.add(member.userId);
    try {
      await widget.apiClient.delete('/admin/users/${member.userId}', authenticated: true);
      if (!mounted) return;
      if (_members.length <= 1 && _page > 1) {
        setState(() => _page--);
      }
      await _load();
      if (!mounted) return;
      _loadRoleCounts();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('User deleted.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error))));
    } finally {
      _busyMemberActionIds.remove(member.userId);
    }
  }

  AdminMember _copyWithVisibility(AdminMember member, String visibilityStatus) => AdminMember(
        userId: member.userId,
        userName: member.userName,
        mobileNumber: member.mobileNumber,
        email: member.email,
        roleName: member.roleName,
        isMobileVerified: member.isMobileVerified,
        isEmailVerified: member.isEmailVerified,
        isActive: member.isActive,
        isDeleted: member.isDeleted,
        createdAtUtc: member.createdAtUtc,
        profileId: member.profileId,
        firstName: member.firstName,
        lastName: member.lastName,
        gender: member.gender,
        profession: member.profession,
        education: member.education,
        approvalStatus: member.approvalStatus,
        visibilityStatus: visibilityStatus,
        isProfileComplete: member.isProfileComplete,
        dateOfBirth: member.dateOfBirth,
        cityName: member.cityName,
        religionName: member.religionName,
        mentorName: member.mentorName,
        mentorUserId: member.mentorUserId,
      );

  Future<void> _loadMentors() async {
    if (_mentorsLoaded) return;
    final response = await widget.apiClient.get('/admin/users?role=Mentor&pageSize=500', authenticated: true);
    final data = response['data'];
    final items = data is Map ? data['items'] : null;
    if (items is! List) throw const FormatException('The mentor list response was not in the expected format.');
    _mentors = items.whereType<Map>().map((item) {
      final json = Map<String, dynamic>.from(item);
      final name = [
        json['firstName']?.toString().trim() ?? '',
        json['lastName']?.toString().trim() ?? '',
      ].where((part) => part.isNotEmpty).join(' ');
      return {
        'id': json['userId']?.toString() ?? '',
        'name': name.isEmpty ? (json['userName']?.toString() ?? 'Mentor') : name,
        'deleted': (json['isDeleted'] == true).toString(),
      };
    }).where((mentor) => mentor['deleted'] != 'true' && mentor['id']!.isNotEmpty).toList();
    _mentorsLoaded = true;
  }

  Future<void> _openMentorManager(AdminMember member) async {
    try {
      await _loadMentors();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error))));
      return;
    }
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    String selectedMentorId = member.mentorUserId ?? '';
    bool busy = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppPalette.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: AppPalette.border, borderRadius: BorderRadius.circular(5)))),
              const SizedBox(height: 18),
              Text('Mentor assignment', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(member.displayName, style: const TextStyle(fontFamily: 'sans-serif', color: AppPalette.secondary, fontSize: 12)),
              const SizedBox(height: 16),
              if (_mentors.isEmpty)
                const Text('No active mentors were returned by the server.')
              else
                PremiumSelectField<String>(
                  key: ValueKey('mentor-${member.userId}'),
                  label: 'Select mentor',
                  value: _mentors.any((mentor) => mentor['id'] == selectedMentorId) ? selectedMentorId : null,
                  options: _mentors.map((mentor) => PremiumSelectOption<String>(
                    value: mentor['id'].toString(),
                    label: mentor['name']?.toString() ?? 'Mentor',
                  )).toList(),
                  onChanged: busy ? null : (value) => setSheetState(() => selectedMentorId = value ?? ''),
                  emptyText: 'No active mentors were returned by the server.',
                ),
              const SizedBox(height: 14),
              if (member.mentorUserId != null && member.mentorUserId!.isNotEmpty)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : () async {
                      setSheetState(() => busy = true);
                      try {
                        await widget.apiClient.delete(
                          '/admin/user-mentor-assignments/${member.userId}/${member.mentorUserId}',
                          authenticated: true,
                        );
                        if (!mounted || !sheetContext.mounted) return;
                        setState(() {
                          _members = _members.map((item) => item.userId == member.userId
                              ? _copyWithMentor(item, name: null, mentorId: null)
                              : item).toList();
                        });
                        Navigator.of(sheetContext).pop();
                        messenger.showSnackBar(const SnackBar(content: Text('Mentor assignment removed.')));
                      } catch (error) {
                        if (sheetContext.mounted) messenger.showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error))));
                      } finally {
                        if (sheetContext.mounted) setSheetState(() => busy = false);
                      }
                    },
                    icon: const Icon(AppIcons.removePerson),
                    label: const Text('Remove current assignment'),
                  ),
                ),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: busy || selectedMentorId.isEmpty ? null : () async {
                    setSheetState(() => busy = true);
                    try {
                      await widget.apiClient.post(
                        '/admin/user-mentor-assignments',
                        body: {'userId': member.userId, 'mentorUserId': selectedMentorId},
                        authenticated: true,
                      );
                      final mentor = _mentors.firstWhere((item) => item['id'] == selectedMentorId);
                      if (!mounted || !sheetContext.mounted) return;
                      setState(() {
                        _members = _members.map((item) => item.userId == member.userId
                            ? _copyWithMentor(item, name: mentor['name'], mentorId: selectedMentorId)
                            : item).toList();
                      });
                      Navigator.of(sheetContext).pop();
                      messenger.showSnackBar(const SnackBar(content: Text('Mentor assigned.')));
                    } catch (error) {
                      if (sheetContext.mounted) messenger.showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error))));
                    } finally {
                      if (sheetContext.mounted) setSheetState(() => busy = false);
                    }
                  },
                  child: busy
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppPalette.champagne))
                      : const Text('Assign mentor'),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  AdminMember _copyWithMentor(AdminMember member, {required String? name, required String? mentorId}) => AdminMember(
        userId: member.userId,
        userName: member.userName,
        mobileNumber: member.mobileNumber,
        email: member.email,
        roleName: member.roleName,
        isMobileVerified: member.isMobileVerified,
        isEmailVerified: member.isEmailVerified,
        isActive: member.isActive,
        isDeleted: member.isDeleted,
        createdAtUtc: member.createdAtUtc,
        profileId: member.profileId,
        firstName: member.firstName,
        lastName: member.lastName,
        gender: member.gender,
        profession: member.profession,
        education: member.education,
        approvalStatus: member.approvalStatus,
        visibilityStatus: member.visibilityStatus,
        isProfileComplete: member.isProfileComplete,
        dateOfBirth: member.dateOfBirth,
        cityName: member.cityName,
        religionName: member.religionName,
        mentorName: name,
        mentorUserId: mentorId,
      );

  String _dateLabel(DateTime? date) {
    if (date == null) return 'Date unavailable';
    return '${date.day.toString().padLeft(2, '0')} ${_month(date.month)} ${date.year}';
  }

  String _month(int month) => const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][month - 1];

  Widget _filter(String label, String value, List<String> options, ValueChanged<String> onChanged) {
    return PremiumSelectField<String>(
      key: ValueKey('$label-$value'),
      label: label,
      value: value,
      compact: true,
      options: options.map((option) => PremiumSelectOption<String>(value: option, label: option)).toList(),
      onChanged: (next) { if (next != null) onChanged(next); },
    );
  }

  @override
  Widget build(BuildContext context) {
    final showSkeleton = _loading && _members.isEmpty && _error == null;
    return RefreshIndicator(
      color: AppPalette.maroon,
      onRefresh: _load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            sliver: SliverToBoxAdapter(
              child: AdminFadeIn(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Search accounts, review biodatas and manage mentor assignments.', style: TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.secondary)),
                  const SizedBox(height: 15),
                  LayoutBuilder(builder: (context, constraints) {
                    final cardWidth = (constraints.maxWidth - 8) / 2;
                    return Wrap(spacing: 8, runSpacing: 8, children: [
                      SizedBox(width: cardWidth, child: _roleCountCard(title: 'All Members', count: _userCount + _mentorCount + _adminCount, role: 'All', icon: AppIcons.members, color: AppPalette.darkMaroon)),
                      SizedBox(width: cardWidth, child: _roleCountCard(title: 'Users', count: _userCount, role: 'User', icon: AppIcons.members, color: const Color(0xFF3979B8))),
                      SizedBox(width: cardWidth, child: _roleCountCard(title: 'Mentors', count: _mentorCount, role: 'Mentor', icon: AppIcons.mentors, color: AppPalette.gold)),
                      SizedBox(width: cardWidth, child: _roleCountCard(title: 'Admins', count: _adminCount, role: 'Admin', icon: AppIcons.shield, color: AppPalette.maroon)),
                    ]);
                  }),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _role == 'All' ? null : () => _selectRoleCard(_role),
                      child: Text(_role == 'All' ? 'All members' : 'Showing $_role · Clear role filter'),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _searchController,
                    onChanged: _onSearch,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Search name, username, email or mobile',
                      prefixIcon: const Icon(AppIcons.search, color: AppPalette.secondary),
                      suffixIcon: _search.isEmpty ? null : IconButton(onPressed: _clearFilters, icon: const Icon(AppIcons.close)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  LayoutBuilder(builder: (context, constraints) {
                    final width = (constraints.maxWidth - 8) / 2;
                    return Wrap(spacing: 8, runSpacing: 8, children: [
                      SizedBox(width: width, child: _filter('Account status', _status, const ['All', 'Active', 'Inactive'], (value) => _changeFilter('status', value))),
                      SizedBox(width: width, child: _filter('Gender', _gender, const ['All', 'Male', 'Female', 'Other'], (value) => _changeFilter('gender', value))),
                      SizedBox(width: width, child: _filter('Profile completion', _completion, const ['All', 'Complete', 'Incomplete'], (value) => _changeFilter('completion', value))),
                    ]);
                  }),
                  if (_hasFilters) Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(onPressed: _clearFilters, icon: const Icon(AppIcons.filter, size: 16), label: const Text('Clear filters')),
                  ),
                  const SizedBox(height: 8),
                ]),
              ),
            ),
          ),
          if (showSkeleton)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
              sliver: SliverList.builder(
                itemCount: 4,
                itemBuilder: (context, index) => const Padding(
                  padding: EdgeInsets.only(bottom: 9),
                  child: AdminShimmer(height: 196, borderRadius: 16),
                ),
              ),
            ),
          if (!_loading && _error != null)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
              sliver: SliverToBoxAdapter(
                child: _MemberStateCard(title: 'Could not load members', message: _error!, action: TextButton.icon(onPressed: _load, icon: const Icon(AppIcons.refresh), label: const Text('Retry'))),
              ),
            ),
          if (!_loading && _error == null && _members.isEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
              sliver: SliverToBoxAdapter(
                child: _MemberStateCard(title: 'No members found', message: _hasFilters ? 'Try changing or clearing the search and filters.' : 'The API returned an empty member list.', action: _hasFilters ? TextButton(onPressed: _clearFilters, child: const Text('Clear filters')) : null),
              ),
            ),
          if (_members.isNotEmpty) ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              sliver: SliverToBoxAdapter(
                child: Row(children: [
                  Text('Showing ${_members.length} of $_totalCount', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Text('Page $_page of $_totalPages', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary)),
                ]),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              sliver: SliverList.builder(
                itemCount: _members.length,
                itemBuilder: (context, index) {
                  final member = _members[index];
                  return AdminFadeIn(
                    key: ValueKey(member.userId),
                    delay: Duration(milliseconds: index * 35),
                    child: _MemberCard(
                      member: member,
                      avatar: _avatars[member.userId],
                      dateLabel: _dateLabel(member.createdAtUtc),
                      onView: () => _openProfile(member),
                      onMentor: () => _openMentorManager(member),
                      onToggleActive: member.roleName == 'Admin' ? null : () => _changeActiveState(member),
                      onToggleVisibility: _canToggleVisibility(member) ? () => _toggleVisibility(member) : null,
                      onDelete: () => _deleteMember(member),
                    ),
                  );
                },
              ),
            ),
            if (_totalPages > 1)
              SliverToBoxAdapter(
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  _PageButton(icon: AppIcons.chevronLeft, onTap: _page <= 1 || _loading ? null : () { setState(() => _page--); _load(); }),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Text('$_page / $_totalPages', style: const TextStyle(fontFamily: 'sans-serif', fontWeight: FontWeight.w700)),
                  ),
                  _PageButton(icon: AppIcons.chevronRight, onTap: _page >= _totalPages || _loading ? null : () { setState(() => _page++); _load(); }),
                ]),
              ),
          ],
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 10, 16, 28),
            sliver: SliverToBoxAdapter(
              child: Text('The API returns newest accounts first and limits each request to 200 records. This screen requests 10 per page.', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.secondary)),
            ),
          ),
        ],
      ),
    );
  }
}

class _PageButton extends StatelessWidget {
  const _PageButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: onTap == null ? AppPalette.background : AppPalette.surface,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppPalette.border)),
            child: Icon(icon, size: 20, color: onTap == null ? AppPalette.border : AppPalette.maroon),
          ),
        ),
      );
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({
    required this.member,
    required this.avatar,
    required this.dateLabel,
    required this.onView,
    required this.onMentor,
    required this.onToggleActive,
    required this.onToggleVisibility,
    required this.onDelete,
  });

  final AdminMember member;
  final Uint8List? avatar;
  final String dateLabel;
  final VoidCallback onView;
  final VoidCallback onMentor;
  final VoidCallback? onToggleActive;
  final VoidCallback? onToggleVisibility;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final statusColor = member.isActive ? const Color(0xFF287A55) : AppPalette.error;
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppPalette.border)),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onView,
          splashColor: AppPalette.champagne.withValues(alpha: .35),
          child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: AppPalette.champagne,
              foregroundColor: AppPalette.maroon,
              backgroundImage: avatar == null ? null : MemoryImage(avatar!),
              child: avatar == null ? Text((member.firstName?.isNotEmpty == true ? member.firstName![0] : member.userName.isNotEmpty ? member.userName[0] : 'U').toUpperCase()) : null,
            ),
            const SizedBox(width: 11),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(member.displayName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppPalette.ink), maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(member.email ?? '@${member.userName}', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary), maxLines: 1, overflow: TextOverflow.ellipsis),
            ])),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(color: statusColor.withValues(alpha: .10), borderRadius: BorderRadius.circular(30)),
              child: Text(member.isActive ? 'Active' : 'Inactive', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, fontWeight: FontWeight.w700, color: statusColor)),
            ),
          ]),
          const SizedBox(height: 12),
          Wrap(spacing: 7, runSpacing: 7, children: [
            _MetaChip(icon: AppIcons.phone, label: member.mobileNumber),
            _MetaChip(icon: AppIcons.profileReviews, label: member.roleName),
            _MetaChip(icon: AppIcons.calendar, label: dateLabel),
            if (member.approvalStatus != null) _MetaChip(icon: AppIcons.profileReviews, label: member.approvalStatus!),
            if (member.visibilityStatus != null) _MetaChip(icon: AppIcons.eye, label: member.visibilityStatus!),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            const Icon(AppIcons.mentors, size: 15, color: AppPalette.gold),
            const SizedBox(width: 6),
            Expanded(child: Text(
              member.mentorName?.trim().isNotEmpty == true ? member.mentorName!.split(',').first.trim() : 'No assigned mentor',
              style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            )),
            Text(member.isProfileComplete ? 'Complete' : 'Incomplete', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, fontWeight: FontWeight.w700, color: member.isProfileComplete ? const Color(0xFF287A55) : AppPalette.error)),
          ]),
          const Divider(height: 20, color: AppPalette.border),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _ActionChip(onTap: onView, icon: AppIcons.eye, label: 'View', color: const Color(0xFF2E6F9E)),
            _ActionChip(onTap: onMentor, icon: AppIcons.mentors, label: 'Mentor', color: AppPalette.gold),
            _ActionChip(
              onTap: onToggleActive,
              icon: member.isActive ? AppIcons.pause : AppIcons.play,
              label: member.isActive ? 'Deactivate' : 'Activate',
              color: member.isActive ? const Color(0xFFBF6A02) : const Color(0xFF287A55),
            ),
            if (onToggleVisibility != null)
              _ActionChip(
                onTap: onToggleVisibility,
                icon: (member.visibilityStatus ?? '').toLowerCase() == 'visible' ? AppIcons.eyeOff : AppIcons.eye,
                label: (member.visibilityStatus ?? '').toLowerCase() == 'visible' ? 'Visibility Off' : 'Visibility On',
                color: const Color(0xFF0E7C86),
              ),
            _ActionChip(onTap: onDelete, icon: AppIcons.delete, label: 'Delete', color: AppPalette.error),
          ]),
          if (member.roleName == 'Admin')
            const Text('Admin accounts cannot be activated or deactivated through this API.', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.secondary)),
        ]),
          ),
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(color: AppPalette.background, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 12, color: AppPalette.secondary),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.secondary)),
        ]),
      );
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({required this.onTap, required this.icon, required this.label, required this.color});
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
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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

class _MemberStateCard extends StatelessWidget {
  const _MemberStateCard({required this.title, required this.message, this.action});
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppPalette.border)),
        child: Column(children: [
          const Icon(AppIcons.members, size: 30, color: AppPalette.gold),
          const SizedBox(height: 9),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'sans-serif', color: AppPalette.secondary, fontSize: 12)),
          if (action != null) action!,
        ]),
      );
}
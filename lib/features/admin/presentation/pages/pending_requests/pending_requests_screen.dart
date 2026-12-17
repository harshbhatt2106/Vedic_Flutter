import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../../../../app/theme/app_icons.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../data/models/admin_profile_review_models.dart';
import '../../widgets/admin_motion.dart';
import 'profile_review_detail_screen.dart';
import '../../../../../core/errors/friendly_error_message.dart';

class PendingRequestsScreen extends StatefulWidget {
  const PendingRequestsScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<PendingRequestsScreen> createState() => _PendingRequestsScreenState();
}

class _PendingRequestsScreenState extends State<PendingRequestsScreen> {
  static const _statuses = ['Pending', 'Approved', 'Rejected', 'All'];
  String _status = 'Pending';
  String _search = '';
  DateTime? _fromDate;
  DateTime? _toDate;
  Timer? _searchTimer;
  Timer? _autoRefreshTimer;
  final TextEditingController _searchController = TextEditingController();
  bool _loading = true;
  String? _error;
  List<AdminQueueProfile> _profiles = [];
  Map<String, Uint8List> _avatars = {};
  int? _pendingCount;
  int? _approvedCount;
  int? _rejectedCount;

  @override
  void initState() {
    super.initState();
    _load();
    // New profile submissions can land at any time while an admin has this
    // queue open, so auto-refresh silently alongside manual pull-to-refresh.
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 45), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _autoRefreshTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  String _dateParam(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    final query = <String, String>{'status': _status};
    if (_search.trim().isNotEmpty) query['search'] = _search.trim();
    if (_fromDate != null) query['fromDate'] = _dateParam(_fromDate!);
    if (_toDate != null) query['toDate'] = _dateParam(_toDate!);
    final uriQuery = Uri(queryParameters: query).query;

    try {
      final results = await Future.wait([
        widget.apiClient.get('/admin/profiles/pending?$uriQuery', authenticated: true),
        widget.apiClient.get('/admin/dashboard', authenticated: true),
      ]);
      final rawProfiles = results[0]['data'];
      final items = rawProfiles is List
          ? rawProfiles.whereType<Map>().map((item) => AdminQueueProfile.fromJson(Map<String, dynamic>.from(item))).toList()
          : <AdminQueueProfile>[];
      items.sort((a, b) {
        final left = a.createdAtUtc ?? DateTime.fromMillisecondsSinceEpoch(0);
        final right = b.createdAtUtc ?? DateTime.fromMillisecondsSinceEpoch(0);
        return _status == 'Pending' ? left.compareTo(right) : right.compareTo(left);
      });
      final stats = results[1]['data'];
      if (!mounted) return;
      setState(() {
        _profiles = items;
        if (stats is Map) {
          _pendingCount = (stats['pendingReviews'] as num?)?.toInt();
          _approvedCount = (stats['approvedProfiles'] as num?)?.toInt();
          _rejectedCount = (stats['rejectedProfiles'] as num?)?.toInt();
        }
        _loading = false;
        if (!silent) _avatars = {};
      });
      _loadAvatars(items);
    } catch (error) {
      if (!mounted) return;
      if (silent) return; // keep showing the last good data, retry on the next tick
      setState(() {
        _error = friendlyErrorMessage(error);
        _loading = false;
      });
    }
  }

  Future<void> _loadAvatars(List<AdminQueueProfile> profiles) async {
    final results = await Future.wait(profiles.map((profile) async {
      try {
        final bytes = await widget.apiClient.getBytes(
          '/admin/users/${profile.userId}/primary-photo',
          authenticated: true,
        );
        return MapEntry<String, Uint8List>(profile.userId, bytes);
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

  void _onSearchChanged(String value) {
    _search = value;
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 350), _load);
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final initial = isFrom ? (_fromDate ?? DateTime.now()) : (_toDate ?? _fromDate ?? DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: isFrom ? DateTime(2000) : (_fromDate ?? DateTime(2000)),
      lastDate: DateTime.now(),
      helpText: isFrom ? 'Submitted from' : 'Submitted until',
    );
    if (picked == null || !mounted) return;
    if (isFrom) {
      if (_toDate != null && picked.isAfter(_toDate!)) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Start date cannot be after end date.')));
        return;
      }
      setState(() => _fromDate = picked);
    } else {
      if (_fromDate != null && picked.isBefore(_fromDate!)) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('End date cannot be before start date.')));
        return;
      }
      setState(() => _toDate = picked);
    }
    _load();
  }

  Future<void> _openProfile(AdminQueueProfile profile) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ProfileReviewDetailScreen(apiClient: widget.apiClient, profile: profile),
      ),
    );
    if (changed == true) _load();
  }

  String _labelForStatus(String status) {
    switch (status.toLowerCase()) {
      case 'submittedforreview':
        return 'Awaiting review';
      case 'approved':
        return 'Approved';
      case 'rejected':
        return 'Changes requested';
      case 'pending':
        return 'Not submitted';
      default:
        return status;
    }
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
        return const Color(0xFF287A55);
      case 'rejected':
        return AppPalette.error;
      case 'submittedforreview':
        return AppPalette.gold;
      default:
        return AppPalette.secondary;
    }
  }

  String _dateLabel(DateTime? date) {
    if (date == null) return 'Date unavailable';
    return '${date.day.toString().padLeft(2, '0')} ${_month(date.month)} ${date.year}';
  }

  String _month(int month) => const [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ][month - 1];

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppPalette.maroon,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          const Text('Inspect each biodata before approving it or requesting changes.', style: TextStyle(fontFamily: 'sans-serif', color: AppPalette.secondary, fontSize: 12)),
          const SizedBox(height: 18),
          AdminFadeIn(child: Row(children: [
            Expanded(child: _CountTile(label: 'Awaiting', value: _pendingCount, color: AppPalette.gold)),
            const SizedBox(width: 9),
            Expanded(child: _CountTile(label: 'Approved', value: _approvedCount, color: const Color(0xFF287A55))),
            const SizedBox(width: 9),
            Expanded(child: _CountTile(label: 'Changes', value: _rejectedCount, color: AppPalette.error)),
          ])),
          const SizedBox(height: 20),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: _statuses.map((status) => Padding(
              padding: const EdgeInsets.only(right: 7),
              child: ChoiceChip(
                label: Text(_statusName(status)),
                selected: _status == status,
                onSelected: (_) {
                  setState(() => _status = status);
                  _load();
                },
                selectedColor: AppPalette.maroon,
                backgroundColor: AppPalette.surface,
                labelStyle: TextStyle(fontFamily: 'sans-serif', fontSize: 12, fontWeight: FontWeight.w600, color: _status == status ? AppPalette.surface : AppPalette.secondary),
                side: BorderSide(color: _status == status ? AppPalette.maroon : AppPalette.border),
              ),
            )).toList()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search name or username',
              prefixIcon: const Icon(AppIcons.search, color: AppPalette.secondary),
              suffixIcon: _search.isEmpty ? null : IconButton(onPressed: () {
                _searchController.clear();
                setState(() => _search = '');
                _load();
              }, icon: const Icon(AppIcons.close)),
            ),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: OutlinedButton.icon(
              onPressed: () => _pickDate(isFrom: true),
              icon: const Icon(AppIcons.calendar, size: 15),
              label: Text(_fromDate == null ? 'From date' : _dateLabel(_fromDate), overflow: TextOverflow.ellipsis),
            )),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton.icon(
              onPressed: () => _pickDate(isFrom: false),
              icon: const Icon(AppIcons.dateRange, size: 15),
              label: Text(_toDate == null ? 'To date' : _dateLabel(_toDate), overflow: TextOverflow.ellipsis),
            )),
          ]),
          if (_fromDate != null || _toDate != null || _search.isNotEmpty) ...[
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () {
                  _searchController.clear();
                  setState(() { _fromDate = null; _toDate = null; _search = ''; });
                  _load();
                },
                icon: const Icon(AppIcons.filter, size: 16),
                label: const Text('Clear filters'),
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (_loading) ...[
            for (var i = 0; i < 4; i++)
              Padding(padding: const EdgeInsets.only(bottom: 9), child: AdminShimmer(height: 128, borderRadius: 18)),
          ],
          if (!_loading && _error != null)
            _StateCard(icon: AppIcons.offline, title: 'Could not load applications', message: _error!, action: TextButton.icon(onPressed: _load, icon: const Icon(AppIcons.refresh), label: const Text('Try again'))),
          if (!_loading && _error == null && _profiles.isEmpty)
            _StateCard(icon: AppIcons.emptyInbox, title: 'No applications found', message: _status == 'Pending' ? 'There are no submitted profiles waiting for review.' : 'No profiles match the selected status and filters.'),
          if (!_loading && _error == null && _profiles.isNotEmpty) ...[
            Row(children: [
              Text('${_profiles.length} profiles', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 12, fontWeight: FontWeight.w700, color: AppPalette.ink)),
              const Spacer(),
              Text(_status == 'Pending' ? 'Oldest first' : 'Newest first', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary)),
            ]),
            const SizedBox(height: 10),
            for (var i = 0; i < _profiles.length; i++)
              AdminFadeIn(
                key: ValueKey(_profiles[i].id),
                delay: Duration(milliseconds: i * 35),
                child: _ProfileQueueCard(
                  profile: _profiles[i],
                  avatar: _avatars[_profiles[i].userId],
                  statusLabel: _labelForStatus(_profiles[i].approvalStatus),
                  statusColor: _statusColor(_profiles[i].approvalStatus),
                  dateLabel: _dateLabel(_profiles[i].createdAtUtc),
                  onTap: () => _openProfile(_profiles[i]),
                ),
              ),
          ],
        ],
      ),
    );
  }

  String _statusName(String status) {
    switch (status) {
      case 'Pending': return 'Awaiting review';
      case 'Rejected': return 'Changes requested';
      default: return status;
    }
  }
}

class _CountTile extends StatelessWidget {
  const _CountTile({required this.label, required this.value, required this.color});
  final String label;
  final int? value;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: AppPalette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppPalette.border),
          boxShadow: [BoxShadow(color: color.withValues(alpha: .10), blurRadius: 14, offset: const Offset(0, 5))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
          const SizedBox(height: 9),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: Text(value?.toString() ?? '—', key: ValueKey(value), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: color)),
          ),
          const SizedBox(height: 3),
          Text(label, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.secondary)),
        ]),
      );
}

class _ProfileQueueCard extends StatelessWidget {
  const _ProfileQueueCard({required this.profile, this.avatar, required this.statusLabel, required this.statusColor, required this.dateLabel, required this.onTap});
  final AdminQueueProfile profile;
  final Uint8List? avatar;
  final String statusLabel;
  final Color statusColor;
  final String dateLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = profile.fullName.isEmpty ? profile.userName : profile.fullName;
    final details = [
      if (profile.age != null) '${profile.age} years',
      profile.gender,
      profile.profession ?? profile.education,
      profile.cityName,
    ].whereType<String>().where((value) => value.isNotEmpty).join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppPalette.border),
        boxShadow: [BoxShadow(color: AppPalette.darkMaroon.withValues(alpha: .05), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          splashColor: AppPalette.champagne.withValues(alpha: .35),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                CircleAvatar(
                  radius: 21,
                  backgroundColor: AppPalette.champagne,
                  foregroundColor: AppPalette.darkMaroon,
                  backgroundImage: avatar == null ? null : MemoryImage(avatar!),
                  child: avatar != null
                      ? null
                      : Text(title.isEmpty ? '?' : title.substring(0, 1).toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                ),
                const SizedBox(width: 11),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppPalette.ink), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text('@${profile.userName}', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary)),
                ])),
                const Icon(AppIcons.chevronRight, color: AppPalette.gold),
              ]),
              if (details.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(details, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary), maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
              const SizedBox(height: 10),
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(color: statusColor.withValues(alpha: .10), borderRadius: BorderRadius.circular(30)),
                  child: Text(statusLabel, style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, fontWeight: FontWeight.w700, color: statusColor)),
                ),
                const Spacer(),
                Text(dateLabel, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.secondary)),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

class _StateCard extends StatelessWidget {
  const _StateCard({required this.icon, required this.title, required this.message, this.action});
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppPalette.border)),
        child: Column(children: [
          Icon(icon, color: AppPalette.gold, size: 30),
          const SizedBox(height: 9),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 5),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'sans-serif', color: AppPalette.secondary, fontSize: 12)),
          if (action != null) action!,
        ]),
      );
}

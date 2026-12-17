import 'package:flutter/material.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../../../core/errors/friendly_error_message.dart';

/// Mirrors MentorSharedProfilesPage.tsx: profiles this mentor has shared
/// with colleagues (Sent), and profiles colleagues have shared with this
/// mentor (Received). Sent shares can be revoked.
class MentorSharedProfilesScreen extends StatefulWidget {
  const MentorSharedProfilesScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<MentorSharedProfilesScreen> createState() => MentorSharedProfilesScreenState();
}

class MentorSharedProfilesScreenState extends State<MentorSharedProfilesScreen> {
  bool _loading = true;
  String? _error;
  bool _sentTab = true;
  List<Map<String, dynamic>> _sent = [];
  List<Map<String, dynamic>> _received = [];
  final Set<String> _revoking = {};
  int? _sentTotal;
  int? _receivedTotal;
  bool _loadingMore = false;
  static const _pageSize = 200;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Public so the shell's top-bar refresh button can reload this page.
  Future<void> refresh() => _load();

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait([
        widget.apiClient.get('/mentor/shares/sent', authenticated: true),
        widget.apiClient.get('/mentor/shares/received', authenticated: true),
      ]);
      final sentRaw = results[0]['data'];
      final receivedRaw = results[1]['data'];
      _sent = sentRaw is List ? sentRaw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
      _received = receivedRaw is List ? receivedRaw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
      _sentTotal = (results[0]['totalCount'] as num?)?.toInt() ?? _sent.length;
      _receivedTotal = (results[1]['totalCount'] as num?)?.toInt() ?? _received.length;
    } catch (e) {
      _error = friendlyErrorMessage(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (!mounted) return;
    setState(() => _loadingMore = true);
    try {
      final list = _sentTab ? _sent : _received;
      final nextPage = (list.length / _pageSize).floor() + 1;
      final path = _sentTab ? '/mentor/shares/sent' : '/mentor/shares/received';
      final result = await widget.apiClient.get('$path?page=$nextPage&pageSize=$_pageSize', authenticated: true);
      final raw = result['data'];
      final more = raw is List ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];
      final total = (result['totalCount'] as num?)?.toInt();
      if (!mounted) return;
      setState(() {
        if (_sentTab) {
          _sent = [..._sent, ...more];
          _sentTotal = total ?? _sentTotal;
        } else {
          _received = [..._received, ...more];
          _receivedTotal = total ?? _receivedTotal;
        }
      });
    } catch (_) {
      /* keep the already-shown list; a transient failure here isn't worth an error screen */
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _revoke(Map<String, dynamic> share) async {
    final shareId = share['id']?.toString() ?? '';
    if (_revoking.contains(shareId)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Revoke this share?'),
        content: Text('${share['mentorFirstName'] ?? ''} will no longer have access to ${share['profileFirstName'] ?? ''}\'s shared profile.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), style: FilledButton.styleFrom(backgroundColor: AppPalette.error), child: const Text('Revoke')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _revoking.add(shareId);
    try {
      await widget.apiClient.delete('/mentor/shares/${share['id']}', authenticated: true);
      if (mounted) setState(() => _sent.removeWhere((s) => s['id'] == share['id']));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Share with ${share['mentorFirstName'] ?? ''} revoked.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
      }
    } finally {
      _revoking.remove(shareId);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator(color: AppPalette.maroon));
    final list = _sentTab ? _sent : _received;
    return RefreshIndicator(
      color: AppPalette.maroon,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_error!, style: const TextStyle(color: AppPalette.error))),
          Row(children: [
            Expanded(child: _tabButton('Sent by me (${_sent.length})', _sentTab, () => setState(() => _sentTab = true))),
            const SizedBox(width: 8),
            Expanded(child: _tabButton('Sent to me (${_received.length})', !_sentTab, () => setState(() => _sentTab = false))),
          ]),
          const SizedBox(height: 14),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(child: Column(children: [
                Icon(_sentTab ? Icons.send_outlined : Icons.inbox_outlined, size: 30, color: AppPalette.secondary),
                const SizedBox(height: 10),
                Text(_sentTab ? 'You haven\'t shared any profiles yet' : 'No profiles shared with you yet', style: const TextStyle(fontWeight: FontWeight.w700), textAlign: TextAlign.center),
                const SizedBox(height: 4),
                Text(_sentTab ? 'Share a profile from My Members to see it here.' : 'When a colleague mentor shares a profile with you, it will show up here.', style: const TextStyle(fontFamily: 'sans-serif', color: AppPalette.secondary, fontSize: 12), textAlign: TextAlign.center),
              ])),
            )
          else ...list.map((share) => Card(
            margin: const EdgeInsets.only(bottom: 10),
            color: AppPalette.surface,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: AppPalette.border)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: const Color(0xFFE8C98A),
                    foregroundColor: const Color(0xFF4D1023),
                    child: Text((share['profileFirstName']?.toString().isNotEmpty ?? false) ? share['profileFirstName'].toString()[0].toUpperCase() : '?'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${share['profileFirstName'] ?? ''} ${share['profileLastName'] ?? ''}'.trim(), style: const TextStyle(fontWeight: FontWeight.w700))),
                ]),
                const SizedBox(height: 10),
                Wrap(spacing: 10, runSpacing: 4, children: [
                  if ((share['profileCityName'] ?? '').toString().isNotEmpty) Text(share['profileCityName'].toString(), style: const TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.secondary)),
                  if ((share['profileProfession'] ?? '').toString().isNotEmpty) Text(share['profileProfession'].toString(), style: const TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.secondary)),
                  if ((share['profileEducation'] ?? '').toString().isNotEmpty) Text(share['profileEducation'].toString(), style: const TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.secondary)),
                ]),
                const SizedBox(height: 8),
                Text(
                  _sentTab
                      ? 'Shared with ${share['mentorFirstName'] ?? ''} ${share['mentorLastName'] ?? ''} (@${share['mentorUserName'] ?? ''})'
                      : 'Shared by ${share['mentorFirstName'] ?? ''} ${share['mentorLastName'] ?? ''} (@${share['mentorUserName'] ?? ''})',
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 4),
                Text(_formatDate(share['createdAtUtc']?.toString()), style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary)),
                if (_sentTab) Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => _revoke(share),
                      icon: const Icon(Icons.close, size: 15, color: AppPalette.error),
                      label: const Text('Revoke share', style: TextStyle(color: AppPalette.error)),
                    ),
                  ),
                ),
              ]),
            ),
          )),
          if ((_sentTab ? _sentTotal : _receivedTotal) != null &&
              list.length < (_sentTab ? _sentTotal! : _receivedTotal!))
            Center(
              child: TextButton(
                onPressed: _loadingMore ? null : _loadMore,
                child: Text(_loadingMore ? 'Loading…' : 'Load more'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _tabButton(String label, bool active, VoidCallback onTap) => OutlinedButton(
    onPressed: onTap,
    style: OutlinedButton.styleFrom(
      backgroundColor: active ? AppPalette.champagne.withValues(alpha: .4) : null,
      side: BorderSide(color: active ? AppPalette.maroon : AppPalette.border),
      foregroundColor: active ? AppPalette.darkMaroon : AppPalette.secondary,
    ),
    child: Text(label, style: const TextStyle(fontSize: 12)),
  );

  String _formatDate(String? iso) {
    final d = DateTime.tryParse(iso ?? '');
    if (d == null) return '';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }
}

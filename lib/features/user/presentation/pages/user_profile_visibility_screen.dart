import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/brand_app_bar.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/errors/friendly_error_message.dart';

/// Mirrors Web's ProfileVisibilityPage.tsx: an additive, opt-in restriction on
/// top of the admin-controlled Visible/Hidden status - when on, only the
/// people picked here can see this member's profile.
class UserProfileVisibilityScreen extends StatefulWidget {
  const UserProfileVisibilityScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<UserProfileVisibilityScreen> createState() => _UserProfileVisibilityScreenState();
}

class _UserProfileVisibilityScreenState extends State<UserProfileVisibilityScreen> {
  bool _loading = true;
  bool _toggling = false;
  bool _restrictToSelected = false;
  String? _error;
  List<Map<String, dynamic>> _allowedViewers = [];
  List<Map<String, dynamic>> _candidates = [];
  bool _searching = false;
  String? _busyId;
  final _searchController = TextEditingController();
  Timer? _searchTimer;
  int _searchToken = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() { _loading = true; _error = null; });
    try {
      final response = await widget.apiClient.get('/user-profile/visibility', authenticated: true);
      final data = response['data'];
      if (!mounted) return;
      setState(() {
        if (data is Map) {
          _restrictToSelected = data['restrictToSelected'] == true;
          final raw = data['allowedViewers'];
          _allowedViewers = raw is List
              ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
              : [];
        }
      });
    } catch (error) {
      if (mounted) setState(() => _error = friendlyErrorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggle() async {
    if (!mounted) return;
    final next = !_restrictToSelected;
    setState(() { _toggling = true; _error = null; });
    try {
      await widget.apiClient.put('/user-profile/visibility', body: {'restrictToSelected': next}, authenticated: true);
      if (mounted) setState(() => _restrictToSelected = next);
    } catch (error) {
      if (mounted) setState(() => _error = friendlyErrorMessage(error));
    } finally {
      if (mounted) setState(() => _toggling = false);
    }
  }

  void _onSearchChanged(String value) {
    _searchTimer?.cancel();
    if (value.trim().isEmpty) {
      setState(() => _candidates = []);
      return;
    }
    _searchTimer = Timer(const Duration(milliseconds: 350), () => _search(value.trim()));
  }

  Future<void> _search(String query) async {
    if (!mounted) return;
    // A request already in flight when the user types again must not overwrite the
    // newer results once it resolves - only ever commit the most recently started search.
    final token = ++_searchToken;
    setState(() => _searching = true);
    try {
      final response = await widget.apiClient.get(
        '/user-profile/visibility/search?query=${Uri.encodeQueryComponent(query)}',
        authenticated: true,
      );
      final raw = response['data'];
      if (!mounted || token != _searchToken) return;
      setState(() {
        _candidates = raw is List
            ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
            : [];
      });
    } catch (_) {
      if (mounted && token == _searchToken) setState(() => _candidates = []);
    } finally {
      if (mounted && token == _searchToken) setState(() => _searching = false);
    }
  }

  Future<void> _addViewer(Map<String, dynamic> candidate) async {
    final userId = (candidate['userId'] ?? '').toString();
    if (userId.isEmpty || !mounted) return;
    setState(() { _busyId = userId; _error = null; });
    try {
      await widget.apiClient.post('/user-profile/visibility/allowed-viewers/$userId', body: {}, authenticated: true);
      if (!mounted) return;
      setState(() {
        _allowedViewers = [
          {
            'viewerUserId': userId,
            'firstName': candidate['firstName'],
            'lastName': candidate['lastName'],
            'cityName': candidate['cityName'],
          },
          ..._allowedViewers,
        ];
        _candidates = _candidates.where((c) => c['userId'] != userId).toList();
      });
    } catch (error) {
      if (mounted) setState(() => _error = friendlyErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _removeViewer(String viewerUserId) async {
    if (!mounted) return;
    setState(() { _busyId = viewerUserId; _error = null; });
    try {
      await widget.apiClient.delete('/user-profile/visibility/allowed-viewers/$viewerUserId', authenticated: true);
      if (!mounted) return;
      setState(() => _allowedViewers = _allowedViewers.where((v) => v['viewerUserId'] != viewerUserId).toList());
    } catch (error) {
      if (mounted) setState(() => _error = friendlyErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: BrandAppBar(title: 'Who can see my profile', icon: Icons.visibility_outlined),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppPalette.maroon))
          : RefreshIndicator(
              color: AppPalette.maroon,
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 30),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Text(_error!, style: const TextStyle(color: AppPalette.error)),
                    ),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppPalette.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppPalette.border),
                    ),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Only let selected people see my profile', style: TextStyle(fontWeight: FontWeight.w700, color: AppPalette.darkMaroon)),
                          const SizedBox(height: 4),
                          Text(
                            _restrictToSelected
                                ? 'On — only the profiles listed below can see you.'
                                : 'Off — visible to every approved member, as normal.',
                            style: const TextStyle(fontSize: 12, color: AppPalette.secondary),
                          ),
                        ]),
                      ),
                      Switch.adaptive(
                        value: _restrictToSelected,
                        activeTrackColor: AppPalette.maroon,
                        onChanged: _toggling ? null : (_) => _toggle(),
                      ),
                    ]),
                  ),
                  if (_restrictToSelected) ...[
                    const SizedBox(height: 16),
                    TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      decoration: const InputDecoration(
                        hintText: 'Search by name or city to add someone…',
                        prefixIcon: Icon(Icons.search_rounded),
                        filled: true,
                      ),
                    ),
                    if (_searchController.text.trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      if (_searching)
                        const Padding(padding: EdgeInsets.all(12), child: Center(child: Text('Searching…')))
                      else if (_candidates.isEmpty)
                        const Padding(padding: EdgeInsets.all(12), child: Center(child: Text('No matching approved profiles found.')))
                      else
                        ..._candidates.map((c) => _row(
                              id: (c['userId'] ?? '').toString(),
                              name: '${c['firstName'] ?? ''} ${c['lastName'] ?? ''}'.trim(),
                              detail: [c['cityName'], c['profession'] ?? c['education']]
                                  .where((v) => v != null && v.toString().isNotEmpty)
                                  .join(' · '),
                              trailing: FilledButton(
                                onPressed: _busyId == c['userId'] ? null : () => _addViewer(c),
                                child: Text(_busyId == c['userId'] ? 'Adding…' : 'Add'),
                              ),
                            )),
                    ],
                    const SizedBox(height: 20),
                    Text('Can currently see your profile (${_allowedViewers.length})',
                        style: const TextStyle(fontWeight: FontWeight.w700, color: AppPalette.darkMaroon)),
                    const SizedBox(height: 10),
                    if (_allowedViewers.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          "You haven't added anyone yet — while this is on, nobody else can see your profile.",
                          style: TextStyle(color: AppPalette.secondary),
                        ),
                      )
                    else
                      ..._allowedViewers.map((v) => _row(
                            id: (v['viewerUserId'] ?? '').toString(),
                            name: '${v['firstName'] ?? ''} ${v['lastName'] ?? ''}'.trim(),
                            detail: (v['cityName'] ?? 'Location not available').toString(),
                            trailing: IconButton(
                              tooltip: 'Remove',
                              onPressed: _busyId == v['viewerUserId'] ? null : () => _removeViewer(v['viewerUserId'].toString()),
                              icon: const Icon(Icons.close_rounded, color: AppPalette.error, size: 19),
                            ),
                          )),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _row({required String id, required String name, required String detail, required Widget trailing}) => Padding(
        key: ValueKey(id),
        padding: const EdgeInsets.only(bottom: 8),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppPalette.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppPalette.border),
          ),
          child: Row(children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppPalette.champagne.withValues(alpha: .4), shape: BoxShape.circle),
              child: const Icon(Icons.person_outline_rounded, color: AppPalette.maroon, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name.isEmpty ? 'VedicVivah member' : name, style: const TextStyle(fontWeight: FontWeight.w600, color: AppPalette.darkMaroon)),
                if (detail.isNotEmpty)
                  Text(detail, style: const TextStyle(fontSize: 11, color: AppPalette.secondary), maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
            trailing,
          ]),
        ),
      );
}

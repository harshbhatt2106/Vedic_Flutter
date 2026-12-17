import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../../../core/errors/friendly_error_message.dart';

/// Mirrors MentorRequestMembersPage.tsx: search a registered member who is
/// not yet assigned to any mentor, select them, then send an assignment
/// request to admin. Also lists this mentor's own past requests.
class MentorRequestMembersScreen extends StatefulWidget {
  const MentorRequestMembersScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<MentorRequestMembersScreen> createState() => MentorRequestMembersScreenState();
}

class MentorRequestMembersScreenState extends State<MentorRequestMembersScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  bool _searching = false;
  List<Map<String, dynamic>> _suggestions = [];
  Map<String, dynamic>? _selected;

  bool _requestsLoading = true;
  List<Map<String, dynamic>> _requests = [];

  bool _sending = false;
  String? _toastMessage;
  bool _toastIsError = false;
  final Set<String> _deleting = {};

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  /// Public so the shell's top-bar refresh button can reload this page.
  Future<void> refresh() => _loadRequests();

  Future<void> _loadRequests() async {
    setState(() => _requestsLoading = true);
    try {
      final r = await widget.apiClient.get('/mentor/user-requests', authenticated: true);
      final raw = r['data'];
      _requests = raw is List ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
    } catch (_) {
      _requests = [];
    } finally {
      if (mounted) setState(() => _requestsLoading = false);
    }
  }

  void _onQueryChanged(String query) {
    setState(() => _selected = null);
    _debounce?.cancel();
    if (query.trim().length < 2) {
      setState(() => _suggestions = []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(query.trim()));
  }

  Future<void> _search(String query) async {
    setState(() => _searching = true);
    try {
      final r = await widget.apiClient.get('/mentor/users/search?query=${Uri.encodeQueryComponent(query)}', authenticated: true);
      final raw = r['data'];
      final results = raw is List ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];
      final pendingPhones = _requests
          .where((req) => req['status']?.toString().toLowerCase() != 'rejected')
          .map((req) => req['requestedMobileNumber']?.toString())
          .toSet();
      _suggestions = results.where((m) => !pendingPhones.contains(m['mobileNumber']?.toString())).toList();
    } catch (_) {
      _suggestions = [];
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _showToast(String message, {bool isError = false}) {
    if (!mounted) return;
    setState(() { _toastMessage = message; _toastIsError = isError; });
    Future.delayed(const Duration(seconds: 3), () { if (mounted) setState(() => _toastMessage = null); });
  }

  Future<void> _sendRequest() async {
    final selected = _selected;
    if (selected == null) {
      _showToast('Search and select a registered member first.', isError: true);
      return;
    }
    setState(() => _sending = true);
    try {
      await widget.apiClient.post('/mentor/user-requests', body: {'userId': selected['userId']}, authenticated: true);
      _showToast('Request sent for ${selected['firstName'] ?? ''} ${selected['lastName'] ?? ''}'.trim() + '.');
      if (!mounted) return;
      setState(() { _selected = null; _suggestions = []; _searchController.clear(); });
      await _loadRequests();
    } catch (e) {
      _showToast(friendlyErrorMessage(e), isError: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _deleteRequest(String requestId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete request'),
        content: const Text('Are you sure you want to delete this request?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _deleting.add(requestId));
    try {
      await widget.apiClient.delete('/mentor/user-requests/$requestId', authenticated: true);
      if (mounted) setState(() => _requests.removeWhere((r) => r['id']?.toString() == requestId));
      _showToast('Request deleted.');
    } catch (e) {
      _showToast(friendlyErrorMessage(e), isError: true);
    } finally {
      if (mounted) setState(() => _deleting.remove(requestId));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        if (_toastMessage != null) Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: (_toastIsError ? AppPalette.error : const Color(0xFF287A55)).withValues(alpha: .1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(_toastMessage!, style: TextStyle(color: _toastIsError ? AppPalette.error : const Color(0xFF287A55))),
        ),
        Card(
          color: AppPalette.surface,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: AppPalette.border)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Request Member Assignment', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 4),
              const Text(
                'Search for a registered member who is not assigned to a mentor, then select the correct person before sending your request.',
                style: TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.secondary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchController,
                enabled: _selected == null,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Enter at least 2 characters of a name or mobile',
                  filled: true,
                  fillColor: AppPalette.background,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppPalette.border)),
                ),
                onChanged: _onQueryChanged,
              ),
              if (_selected != null) Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(children: [
                  const Icon(Icons.check_circle, size: 15, color: Color(0xFF287A55)),
                  const SizedBox(width: 6),
                  Expanded(child: Text('Selected: ${_selected!['firstName'] ?? ''} ${_selected!['lastName'] ?? ''} · ${_selected!['mobileNumber'] ?? ''}'.trim(), style: const TextStyle(fontSize: 12))),
                  IconButton(icon: const Icon(Icons.close, size: 16), onPressed: () => setState(() { _selected = null; _searchController.clear(); })),
                ]),
              ),
              if (_selected == null && _searchController.text.trim().length >= 2) Container(
                margin: const EdgeInsets.only(top: 6),
                constraints: const BoxConstraints(maxHeight: 220),
                decoration: BoxDecoration(border: Border.all(color: AppPalette.border), borderRadius: BorderRadius.circular(10)),
                child: _searching
                    ? const Padding(padding: EdgeInsets.all(12), child: Text('Searching registered members…', style: TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.secondary)))
                    : _suggestions.isEmpty
                        ? const Padding(padding: EdgeInsets.all(12), child: Text('No unassigned registered members match your search.', style: TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.secondary)))
                        : ListView.builder(
                            shrinkWrap: true,
                            itemCount: _suggestions.length,
                            itemBuilder: (_, i) {
                              final m = _suggestions[i];
                              return ListTile(
                                dense: true,
                                leading: CircleAvatar(radius: 14, child: Text((m['firstName']?.toString().isNotEmpty ?? false) ? m['firstName'].toString()[0].toUpperCase() : '?')),
                                title: Text('${m['firstName'] ?? ''} ${m['lastName'] ?? ''}'.trim()),
                                subtitle: Text(m['mobileNumber']?.toString() ?? ''),
                                onTap: () => setState(() { _selected = m; _suggestions = []; }),
                              );
                            },
                          ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _selected == null || _sending ? null : _sendRequest,
                  icon: const Icon(Icons.send, size: 16),
                  label: Text(_sending ? 'Sending…' : 'Send Request'),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 20),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('My Requests', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          Text('${_requests.length} ${_requests.length == 1 ? 'request' : 'requests'}', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.secondary)),
        ]),
        const SizedBox(height: 10),
        if (_requestsLoading)
          const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Center(child: CircularProgressIndicator(color: AppPalette.maroon)))
        else if (_requests.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(child: Text('No requests yet. Search for an unassigned registered member above to send your first request.', style: TextStyle(fontFamily: 'sans-serif', color: AppPalette.secondary, fontSize: 12), textAlign: TextAlign.center)),
          )
        else ..._requests.map((req) {
          final status = req['status']?.toString() ?? 'Pending';
          final color = status == 'Fulfilled' ? const Color(0xFF287A55) : status == 'Rejected' ? AppPalette.error : AppPalette.gold;
          final requestId = req['id']?.toString() ?? '';
          final deleting = _deleting.contains(requestId);
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            color: AppPalette.surface,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: AppPalette.border)),
            child: ListTile(
              title: Text(req['requestedName']?.toString() ?? ''),
              subtitle: Text(req['requestedMobileNumber']?.toString() ?? ''),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(7)),
                    child: Text(status, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color)),
                  ),
                  const SizedBox(height: 4),
                  Text(_formatDate(req['createdAtUtc']?.toString()), style: const TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.secondary)),
                ]),
                const SizedBox(width: 4),
                deleting
                    ? const SizedBox(width: 32, height: 32, child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator(strokeWidth: 2)))
                    : IconButton(
                        tooltip: 'Delete request',
                        icon: const Icon(Icons.delete_outline, size: 19, color: AppPalette.error),
                        onPressed: requestId.isEmpty ? null : () => _deleteRequest(requestId),
                      ),
              ]),
            ),
          );
        }),
      ],
    );
  }

  String _formatDate(String? iso) {
    final d = DateTime.tryParse(iso ?? '');
    if (d == null) return '';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }
}

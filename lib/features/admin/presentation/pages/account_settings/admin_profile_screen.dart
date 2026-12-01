import 'package:flutter/material.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';

/// Mirrors AdminProfilePage.xaml.cs / AdminProfileService: GET /account.
/// Read-only — the MAUI Admin profile page has no edit controls (unlike the
/// User-facing AccountSettingsPage); it only renders Username, Email,
/// First name, Last name and Role.
class AdminProfileScreen extends StatefulWidget {
  const AdminProfileScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<AdminProfileScreen> createState() => _AdminProfileScreenState();
}

class _AdminProfileScreenState extends State<AdminProfileScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _profile;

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
      final response = await widget.apiClient.get('/account', authenticated: true);
      final raw = response['data'];
      if (raw is! Map) throw const FormatException('Unable to load your profile.');
      if (!mounted) return;
      setState(() {
        _profile = Map<String, dynamic>.from(raw);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString().replaceFirst('ApiException: ', '');
        _loading = false;
      });
    }
  }

  String _text(String key) {
    final value = _profile?[key];
    return value == null ? '' : value.toString();
  }

  @override
  Widget build(BuildContext context) {
    final firstName = _text('firstName');
    final lastName = _text('lastName');
    final userName = _text('userName');
    final name = [firstName, lastName].where((v) => v.trim().isNotEmpty).join(' ');
    final displayName = name.isEmpty ? userName : name;
    final initials = displayName.isEmpty
        ? '?'
        : displayName.split(' ').where((p) => p.isNotEmpty).take(2).map((p) => p[0].toUpperCase()).join();

    final rows = <MapEntry<String, String>>[
      MapEntry('Username', userName),
      MapEntry('Email', _text('email')),
      MapEntry('First name', firstName),
      MapEntry('Last name', lastName),
      MapEntry('Role', _text('role')),
    ].where((e) => e.value.trim().isNotEmpty).toList();

    return RefreshIndicator(
      color: AppPalette.maroon,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          const Text('ACCOUNT', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, letterSpacing: 1.8, color: AppPalette.gold, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text('My profile', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 14),
          if (_loading && _profile == null)
            const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: AppPalette.maroon))),
          if (!_loading && _error != null)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppPalette.border)),
              child: Column(children: [
                Text(_error!, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'sans-serif', color: AppPalette.secondary, fontSize: 12)),
                const SizedBox(height: 10),
                TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Try again')),
              ]),
            ),
          if (!_loading && _error == null && _profile != null) ...[
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppPalette.border)),
              child: Row(children: [
                CircleAvatar(radius: 30, backgroundColor: AppPalette.champagne, foregroundColor: AppPalette.maroon, child: Text(initials, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(displayName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppPalette.ink)),
                  const Text('Administrator', style: TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.secondary)),
                  if (userName.isNotEmpty) Text('@$userName', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.gold)),
                ])),
              ]),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppPalette.border)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('ACCOUNT', style: TextStyle(fontFamily: 'sans-serif', fontSize: 9, letterSpacing: 1.2, color: AppPalette.gold, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                ...rows.map((entry) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(flex: 4, child: Text(entry.key, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.secondary))),
                        Expanded(flex: 6, child: Text(entry.value, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 13, color: AppPalette.ink))),
                      ]),
                    )),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}

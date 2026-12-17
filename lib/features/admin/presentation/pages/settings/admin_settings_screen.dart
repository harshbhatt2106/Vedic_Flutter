import 'package:flutter/material.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../data/models/admin_app_settings.dart';
import '../../../../../core/errors/friendly_error_message.dart';

/// Mirrors AdminSettingsPage.xaml.cs / AdminSettingsService +
/// AdminMentorService.GetMentorsAsync (AdminManagementServices.cs):
/// GET /admin/settings, GET /admin/users?page=1&pageSize=200&role=Mentor,
/// PUT /admin/settings/age-gap/enabled { enabled },
/// PUT /admin/settings/age-gap/{gender} { olderYears, youngerYears },
/// PUT /admin/settings/default-mentors { mentorUserIds }.
/// Default mentors and the age-gap enabled toggle save immediately
/// (optimistic, rolled back on failure); per-gender age-gap values only
/// save when its Save button is tapped.
class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _MentorItem {
  final String userId;
  final String userName;
  final String displayName;
  final bool isDeleted;
  _MentorItem({required this.userId, required this.userName, required this.displayName, required this.isDeleted});

  factory _MentorItem.fromJson(Map<String, dynamic> json) {
    final name = [json['firstName'], json['lastName']].where((v) => v != null && v.toString().trim().isNotEmpty).join(' ');
    final userName = json['userName']?.toString() ?? '';
    return _MentorItem(
      userId: json['userId']?.toString() ?? '',
      userName: userName,
      displayName: name.isEmpty ? userName : name,
      isDeleted: json['isDeleted'] == true,
    );
  }
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  bool _loaded = false;
  bool _loading = true;
  String? _error;

  List<_MentorItem> _mentors = [];
  final Map<String, bool> _mentorSelected = {};
  // Default-mentor ids saved on the backend that no longer match an active
  // mentor (the mentor account was later deleted). Mirrors AdminSettingsPage.tsx:
  // these stay selected until an admin explicitly removes them, instead of
  // being silently dropped the next time any other mentor checkbox is toggled.
  final Set<String> _staleDefaultMentorIds = {};
  bool _savingMentors = false;
  String? _mentorStatus;
  Color _mentorStatusColor = AppPalette.secondary;
  final _mentorSearchController = TextEditingController();

  int _maleOlder = 1;
  int _maleYounger = 1;
  int _femaleOlder = 1;
  int _femaleYounger = 1;
  bool _ageGapEnabled = true;
  bool _savingMale = false;
  bool _savingFemale = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _mentorSearchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _loaded = false;
    });
    try {
      final results = await Future.wait([
        widget.apiClient.get('/admin/settings', authenticated: true),
        widget.apiClient.get('/admin/users?page=1&pageSize=200&role=Mentor', authenticated: true),
      ]);
      final settingsRaw = results[0]['data'];
      if (settingsRaw is! Map) throw const FormatException('Unable to load settings.');
      final settings = AdminAppSettings.fromJson(Map<String, dynamic>.from(settingsRaw));

      final mentorsData = results[1]['data'];
      final mentorItems = mentorsData is Map ? mentorsData['items'] : null;
      final mentors = mentorItems is List
          ? mentorItems.whereType<Map>().map((m) => _MentorItem.fromJson(Map<String, dynamic>.from(m))).where((m) => !m.isDeleted).toList()
          : <_MentorItem>[];

      if (!mounted) return;
      setState(() {
        _maleOlder = settings.maleOlderYears;
        _maleYounger = settings.maleYoungerYears;
        _femaleOlder = settings.femaleOlderYears;
        _femaleYounger = settings.femaleYoungerYears;
        _ageGapEnabled = settings.ageGapEnabled;
        _mentors = mentors;
        _mentorSelected.clear();
        for (final m in mentors) {
          _mentorSelected[m.userId] = settings.defaultMentorUserIds.contains(m.userId);
        }
        _staleDefaultMentorIds
          ..clear()
          ..addAll(settings.defaultMentorUserIds.where((id) => !mentors.any((m) => m.userId == id)));
        _loaded = true;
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

  Future<void> _toggleMentor(String mentorId) async {
    if (!_loaded || _savingMentors) return;
    final previous = Map<String, bool>.from(_mentorSelected);
    setState(() {
      _mentorSelected[mentorId] = !(_mentorSelected[mentorId] ?? false);
      _savingMentors = true;
      _error = null;
      _mentorStatus = 'Saving…';
      _mentorStatusColor = AppPalette.secondary;
    });

    final selected = [
      ..._mentorSelected.entries.where((e) => e.value).map((e) => e.key),
      ..._staleDefaultMentorIds,
    ];
    try {
      await widget.apiClient.put('/admin/settings/default-mentors', body: {'mentorUserIds': selected}, authenticated: true);
      if (!mounted) return;
      setState(() {
        _mentorStatus = selected.isEmpty ? 'Default mentor cleared.' : '${selected.length} default mentor${selected.length > 1 ? 's' : ''} saved.';
        _mentorStatusColor = const Color(0xFF2E7D32);
        _savingMentors = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _mentorSelected.clear();
        _mentorSelected.addAll(previous);
        _mentorStatus = null;
        _error = friendlyErrorMessage(error);
        _savingMentors = false;
      });
    }
  }

  Future<void> _toggleAgeGapEnabled(bool value) async {
    setState(() {
      _ageGapEnabled = value;
      _error = null;
    });
    try {
      await widget.apiClient.put('/admin/settings/age-gap/enabled', body: {'enabled': value}, authenticated: true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _ageGapEnabled = !value;
        _error = friendlyErrorMessage(error);
      });
    }
  }

  int _clampGap(int v) => v < 1 ? 1 : (v > 20 ? 20 : v);

  Future<void> _saveGenderGap(String gender, int older, int younger) async {
    if (!_loaded || !_ageGapEnabled) return;
    if (older < 1 || older > 20 || younger < 1 || younger > 20) {
      setState(() => _error = 'Age gap must be between 1 and 20.');
      return;
    }
    setState(() {
      if (gender == 'male') {
        _savingMale = true;
      } else {
        _savingFemale = true;
      }
      _error = null;
    });
    try {
      await widget.apiClient.put('/admin/settings/age-gap/$gender', body: {'olderYears': older, 'youngerYears': younger}, authenticated: true);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Saved'),
          content: Text('${gender == 'male' ? 'Male' : 'Female'} age gap saved: +$older / -$younger years.'),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = friendlyErrorMessage(error));
    } finally {
      if (mounted) {
        setState(() {
          _savingMale = false;
          _savingFemale = false;
        });
      }
    }
  }

  String _ageGapHint(bool male, int older, int younger) {
    const exampleAge = 22;
    final who = male ? 'Boy' : 'Girl';
    final other = male ? 'girls' : 'boys';
    return '$who age $exampleAge → finds $other aged ${exampleAge - younger}–${exampleAge + older}';
  }

  @override
  Widget build(BuildContext context) {
    final search = _mentorSearchController.text.trim().toLowerCase();
    final visibleMentors = search.isEmpty
        ? _mentors
        : _mentors.where((m) => m.displayName.toLowerCase().contains(search) || m.userName.toLowerCase().contains(search)).toList();
    final selectedMentors = _mentors.where((m) => _mentorSelected[m.userId] == true).toList();

    return RefreshIndicator(
      color: AppPalette.maroon,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          const SizedBox(height: 4),
          if (_loading && !_loaded)
            const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: AppPalette.maroon))),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: const Color(0xFFFDF3F4), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE3B4B8))),
                child: Row(children: [
                  Expanded(child: Text(_error!, style: const TextStyle(color: Color(0xFF8B3240), fontSize: 12))),
                  TextButton(onPressed: _load, child: const Text('Retry')),
                ]),
              ),
            ),
          if (_loaded) ...[
            _buildMentorSection(visibleMentors, selectedMentors),
            const SizedBox(height: 18),
            _buildAgeGapSection(),
          ],
        ],
      ),
    );
  }

  Widget _buildMentorSection(List<_MentorItem> visibleMentors, List<_MentorItem> selectedMentors) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppPalette.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Default mentors', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 4),
        const Text('New members without a chosen mentor are assigned to these by default.', style: TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary)),
        const SizedBox(height: 10),
        if (selectedMentors.isNotEmpty) ...[
          Row(children: [Text('${selectedMentors.length} selected', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, fontWeight: FontWeight.w700))]),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: selectedMentors
                .map((m) => InputChip(
                      label: Text(m.displayName),
                      onDeleted: _savingMentors ? null : () => _toggleMentor(m.userId),
                    ))
                .toList(),
          ),
          const SizedBox(height: 10),
        ],
        if (_mentorStatus != null) ...[
          Text(_mentorStatus!, style: TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: _mentorStatusColor)),
          const SizedBox(height: 8),
        ],
        TextField(
          controller: _mentorSearchController,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(hintText: 'Search mentors…', prefixIcon: Icon(Icons.search, size: 18)),
        ),
        const SizedBox(height: 8),
        if (visibleMentors.isEmpty)
          const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Text('No mentors found.', style: TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.secondary)))
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 260),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: visibleMentors.length,
              separatorBuilder: (_, __) => const Divider(height: 1, color: AppPalette.border),
              itemBuilder: (context, index) {
                final mentor = visibleMentors[index];
                final selected = _mentorSelected[mentor.userId] ?? false;
                return CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: selected,
                  onChanged: _savingMentors ? null : (_) => _toggleMentor(mentor.userId),
                  title: Text(mentor.displayName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  subtitle: Text('@${mentor.userName}', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary)),
                );
              },
            ),
          ),
      ]),
    );
  }

  Widget _buildAgeGapSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppPalette.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(
              _ageGapEnabled ? 'Age gap filter: ON' : 'Age gap filter: OFF',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
          ),
          Switch(value: _ageGapEnabled, activeColor: AppPalette.darkMaroon, onChanged: _toggleAgeGapEnabled),
        ]),
        Text(
          _ageGapEnabled ? 'Gender-specific age limits applied in Discover.' : 'No age restriction — users can find profiles of any age.',
          style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary),
        ),
        const SizedBox(height: 16),
        _buildGenderGapRow(
          title: 'Male',
          older: _maleOlder,
          younger: _maleYounger,
          saving: _savingMale,
          onOlderChanged: (v) => setState(() => _maleOlder = _clampGap(v)),
          onYoungerChanged: (v) => setState(() => _maleYounger = _clampGap(v)),
          onSave: () => _saveGenderGap('male', _maleOlder, _maleYounger),
          hint: _ageGapHint(true, _maleOlder, _maleYounger),
        ),
        const SizedBox(height: 14),
        _buildGenderGapRow(
          title: 'Female',
          older: _femaleOlder,
          younger: _femaleYounger,
          saving: _savingFemale,
          onOlderChanged: (v) => setState(() => _femaleOlder = _clampGap(v)),
          onYoungerChanged: (v) => setState(() => _femaleYounger = _clampGap(v)),
          onSave: () => _saveGenderGap('female', _femaleOlder, _femaleYounger),
          hint: _ageGapHint(false, _femaleOlder, _femaleYounger),
        ),
      ]),
    );
  }

  Widget _buildGenderGapRow({
    required String title,
    required int older,
    required int younger,
    required bool saving,
    required ValueChanged<int> onOlderChanged,
    required ValueChanged<int> onYoungerChanged,
    required VoidCallback onSave,
    required String hint,
  }) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: _Stepper(label: 'Older', value: older, prefix: '+', enabled: _ageGapEnabled, onChanged: onOlderChanged)),
        const SizedBox(width: 10),
        Expanded(child: _Stepper(label: 'Younger', value: younger, prefix: '-', enabled: _ageGapEnabled, onChanged: onYoungerChanged)),
      ]),
      const SizedBox(height: 6),
      Text(hint, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary)),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: _ageGapEnabled && !saving ? onSave : null,
        child: saving
            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
            : Text('Save $title'),
      ),
    ]);
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.label, required this.value, required this.prefix, required this.enabled, required this.onChanged});
  final String label;
  final int value;
  final String prefix;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(color: AppPalette.background, borderRadius: BorderRadius.circular(12)),
      child: Column(children: [
        Text(label, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.secondary)),
        const SizedBox(height: 4),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(onPressed: enabled ? () => onChanged(value - 1) : null, icon: const Icon(Icons.remove_circle_outline, size: 20)),
          Text('$prefix$value yr${value != 1 ? 's' : ''}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          IconButton(onPressed: enabled ? () => onChanged(value + 1) : null, icon: const Icon(Icons.add_circle_outline, size: 20)),
        ]),
      ]),
    );
  }
}

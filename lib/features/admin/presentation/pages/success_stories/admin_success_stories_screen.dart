import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../data/models/admin_success_story.dart';

/// Mirrors AdminSuccessStoriesPage.xaml.cs / AdminSuccessStoriesService
/// (AdminManagementServices.cs): GET/POST/PUT/DELETE /admin/success-stories,
/// plus a husband/wife member picker sourced from GET /admin/users?pageSize=200
/// (same page used by the Members screen's pool, reused here).
class AdminSuccessStoriesScreen extends StatefulWidget {
  const AdminSuccessStoriesScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<AdminSuccessStoriesScreen> createState() => _AdminSuccessStoriesScreenState();
}

class _AdminSuccessStoriesScreenState extends State<AdminSuccessStoriesScreen> {
  bool _loading = true;
  String? _error;
  List<AdminSuccessStory> _stories = [];
  List<AdminStoryMemberOption>? _memberPool;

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
      final response = await widget.apiClient.get('/admin/success-stories', authenticated: true);
      final raw = response['data'];
      final items = raw is List
          ? raw.whereType<Map>().map((item) => AdminSuccessStory.fromJson(Map<String, dynamic>.from(item))).toList()
          : <AdminSuccessStory>[];
      if (!mounted) return;
      setState(() {
        _stories = items;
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

  Future<List<AdminStoryMemberOption>> _loadMemberPool() async {
    if (_memberPool != null) return _memberPool!;
    try {
      final response = await widget.apiClient.get('/admin/users?page=1&pageSize=200', authenticated: true);
      final data = response['data'];
      final items = data is Map ? data['items'] : null;
      _memberPool = items is List
          ? items.whereType<Map>().map((item) => AdminStoryMemberOption.fromJson(Map<String, dynamic>.from(item))).toList()
          : <AdminStoryMemberOption>[];
    } catch (_) {
      _memberPool = [];
    }
    return _memberPool!;
  }

  Future<void> _togglePublish(AdminSuccessStory story) async {
    final body = {
      'husbandName': story.husbandName,
      'wifeName': story.wifeName,
      'marriedOn': story.marriedOn.length >= 10 ? story.marriedOn.substring(0, 10) : story.marriedOn,
      'message': story.message,
      'isPublished': !story.isPublished,
      'husbandUserId': story.husbandUserId,
      'wifeUserId': story.wifeUserId,
    };
    try {
      await widget.apiClient.put('/admin/success-stories/${story.id}', body: body, authenticated: true);
      if (!mounted) return;
      await _load();
    } catch (error) {
      if (!mounted) return;
      await _showError(error);
    }
  }

  Future<void> _delete(AdminSuccessStory story) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Story'),
        content: Text('Delete the story for ${story.husbandName} & ${story.wifeName}? This cannot be undone.'),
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
    if (confirmed != true) return;
    try {
      await widget.apiClient.delete('/admin/success-stories/${story.id}', authenticated: true);
      if (!mounted) return;
      await _load();
    } catch (error) {
      if (!mounted) return;
      await _showError(error);
    }
  }

  Future<void> _showError(Object error) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Error'),
        content: Text(error.toString().replaceFirst('ApiException: ', '')),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
      ),
    );
  }

  Future<void> _openForm(AdminSuccessStory? existing) async {
    final pool = await _loadMemberPool();
    if (!mounted) return;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppPalette.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => _StoryFormSheet(apiClient: widget.apiClient, existing: existing, memberPool: pool),
    );
    if (saved == true) await _load();
  }

  String _dateLabel(String marriedOn) {
    final parsed = DateTime.tryParse(marriedOn);
    if (parsed == null) return marriedOn;
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${parsed.day.toString().padLeft(2, '0')} ${months[parsed.month - 1]} ${parsed.year}';
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppPalette.maroon,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          const Text('HOMEPAGE', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, letterSpacing: 1.8, color: AppPalette.gold, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Row(children: [
            Expanded(child: Text('Success stories', style: Theme.of(context).textTheme.headlineMedium)),
            FilledButton.icon(onPressed: () => _openForm(null), icon: const Icon(Icons.add, size: 18), label: const Text('Add')),
          ]),
          const SizedBox(height: 14),
          if (_loading && _stories.isEmpty)
            const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: AppPalette.maroon))),
          if (!_loading && _error != null)
            _StateCard(message: _error!, action: TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Try again'))),
          if (!_loading && _error == null && _stories.isEmpty)
            const _StateCard(message: 'No success stories yet.'),
          if (_stories.isNotEmpty)
            ..._stories.map((story) => _StoryCard(
                  story: story,
                  dateLabel: _dateLabel(story.marriedOn),
                  onEdit: () => _openForm(story),
                  onTogglePublish: () => _togglePublish(story),
                  onDelete: () => _delete(story),
                )),
        ],
      ),
    );
  }
}

class _StoryCard extends StatelessWidget {
  const _StoryCard({required this.story, required this.dateLabel, required this.onEdit, required this.onTogglePublish, required this.onDelete});
  final AdminSuccessStory story;
  final String dateLabel;
  final VoidCallback onEdit;
  final VoidCallback onTogglePublish;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final statusBg = story.isPublished ? const Color(0xFFE8F5EC) : const Color(0xFFF5EDE8);
    final statusFg = story.isPublished ? const Color(0xFF2B6B3A) : const Color(0xFF7A4028);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppPalette.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('${story.husbandName}  ♡  ${story.wifeName}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, fontStyle: FontStyle.italic, color: AppPalette.ink))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(7)),
            child: Text(story.isPublished ? '● Published' : '○ Draft', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, fontWeight: FontWeight.w700, color: statusFg)),
          ),
        ]),
        const SizedBox(height: 4),
        Text(dateLabel, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 10, fontWeight: FontWeight.w700, color: AppPalette.gold)),
        const SizedBox(height: 6),
        Text('"${story.message}"', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 13, color: Color(0xFF5A4A44))),
        const Divider(height: 18, color: AppPalette.border),
        Row(children: [
          TextButton(onPressed: onEdit, child: const Text('Edit')),
          const SizedBox(width: 6),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: story.isPublished ? const Color(0xFF7A4028) : const Color(0xFF2B6B3A)),
            onPressed: onTogglePublish,
            child: Text(story.isPublished ? 'Unpublish' : 'Publish'),
          ),
          const SizedBox(width: 6),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppPalette.error),
            onPressed: onDelete,
            child: const Text('Delete'),
          ),
        ]),
      ]),
    );
  }
}

class _StateCard extends StatelessWidget {
  const _StateCard({required this.message, this.action});
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppPalette.border)),
        child: Column(children: [
          const Icon(Icons.favorite_border, size: 30, color: AppPalette.gold),
          const SizedBox(height: 9),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'sans-serif', color: AppPalette.secondary, fontSize: 12)),
          if (action != null) action!,
        ]),
      );
}

/// Mirrors OpenFormAsync in AdminSuccessStoriesPage.xaml.cs. The husband/wife
/// fields are free-text (filtered to letters/space/./'/-), with a type-ahead
/// suggestion list from the member pool filtered by gender; picking a
/// suggestion links that user's ID, but a plain typed name is also valid
/// (husbandUserId/wifeUserId simply stay null) — same as MAUI.
/// The Publish toggle (and its note) is only shown when editing, matching
/// MAUI; new stories are always created unpublished.
class _StoryFormSheet extends StatefulWidget {
  const _StoryFormSheet({required this.apiClient, required this.existing, required this.memberPool});
  final ApiClient apiClient;
  final AdminSuccessStory? existing;
  final List<AdminStoryMemberOption> memberPool;

  @override
  State<_StoryFormSheet> createState() => _StoryFormSheetState();
}

class _StoryFormSheetState extends State<_StoryFormSheet> {
  static final _nameFilter = RegExp(r"[^a-zA-Z .'\-]");

  late final TextEditingController _husbandController;
  late final TextEditingController _wifeController;
  late final TextEditingController _messageController;
  String? _husbandUserId;
  String? _wifeUserId;
  DateTime? _marriedOn;
  bool _isPublished = false;
  String? _error;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;
  List<AdminStoryMemberOption> get _maleUsers => widget.memberPool.where((u) => (u.gender ?? '').toLowerCase() == 'male').toList();
  List<AdminStoryMemberOption> get _femaleUsers => widget.memberPool.where((u) => (u.gender ?? '').toLowerCase() == 'female').toList();

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _husbandController = TextEditingController(text: e?.husbandName ?? '');
    _wifeController = TextEditingController(text: e?.wifeName ?? '');
    _messageController = TextEditingController(text: e?.message ?? '');
    _husbandUserId = e?.husbandUserId;
    _wifeUserId = e?.wifeUserId;
    _isPublished = e?.isPublished ?? false;
    if (e != null) {
      final raw = e.marriedOn.length >= 10 ? e.marriedOn.substring(0, 10) : e.marriedOn;
      _marriedOn = DateTime.tryParse(raw);
    }
  }

  @override
  void dispose() {
    _husbandController.dispose();
    _wifeController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  bool get _publishNoteVisible =>
      _husbandUserId != null && _wifeUserId != null && (widget.existing == null || !widget.existing!.isPublished) && _isPublished;

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _marriedOn ?? DateTime.now(),
      firstDate: DateTime(1950),
      lastDate: DateTime.now(),
      helpText: 'Wedding date',
    );
    if (picked == null) return;
    setState(() => _marriedOn = picked);
  }

  Future<void> _save() async {
    if (_saving) return;
    final husband = _husbandController.text.trim();
    final wife = _wifeController.text.trim();
    final message = _messageController.text.trim();
    if (husband.isEmpty || wife.isEmpty || _marriedOn == null || message.isEmpty) {
      setState(() => _error = 'All fields are required.');
      return;
    }
    if (message.length < 10) {
      setState(() => _error = 'Story must be at least 10 characters.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    final body = {
      'husbandName': husband,
      'wifeName': wife,
      'marriedOn': '${_marriedOn!.year.toString().padLeft(4, '0')}-${_marriedOn!.month.toString().padLeft(2, '0')}-${_marriedOn!.day.toString().padLeft(2, '0')}',
      'message': message,
      'isPublished': _isEdit ? _isPublished : false,
      'husbandUserId': _husbandUserId,
      'wifeUserId': _wifeUserId,
    };
    try {
      if (_isEdit) {
        await widget.apiClient.put('/admin/success-stories/${widget.existing!.id}', body: body, authenticated: true);
      } else {
        await widget.apiClient.post('/admin/success-stories', body: body, authenticated: true);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString().replaceFirst('ApiException: ', '');
        _saving = false;
      });
    }
  }

  // Mirrors RefreshSuggestions in AdminSuccessStoriesPage.xaml.cs: a plain
  // text field with an inline suggestion list below it. Typing clears any
  // previous selection (husbandUserId/wifeUserId -> null); tapping a
  // suggestion fills the field and records that member's ID. A typed name
  // with no suggestion picked is still a valid, unlinked entry.
  Widget _buildPicker({
    required TextEditingController controller,
    required String label,
    required List<AdminStoryMemberOption> source,
    required String? selectedUserId,
    required ValueChanged<AdminStoryMemberOption?> onPick,
    required String emptyText,
  }) {
    final query = controller.text.trim();
    final showSuggestions = query.isNotEmpty && selectedUserId == null;
    final matches = showSuggestions
        ? source.where((u) => u.label.toLowerCase().contains(query.toLowerCase())).take(8).toList()
        : const <AdminStoryMemberOption>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: controller,
          maxLength: 100,
          inputFormatters: [FilteringTextInputFormatter.deny(_nameFilter)],
          decoration: InputDecoration(
            labelText: label,
            hintText: 'Search $label by name…',
            prefixIcon: const Icon(Icons.person_search_outlined, color: AppPalette.gold),
            suffixIcon: controller.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear name',
                    onPressed: () {
                      controller.clear();
                      if (selectedUserId != null) onPick(null);
                      setState(() {});
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
          ),
          onChanged: (_) {
            if (selectedUserId != null) onPick(null);
            setState(() {});
          },
        ),
        if (selectedUserId != null)
          Padding(
            padding: const EdgeInsets.only(top: 3, left: 3),
            child: Row(
              children: [
                const Icon(Icons.verified_rounded, size: 14, color: AppPalette.gold),
                const SizedBox(width: 6),
                const Text(
                  'Linked to an existing member profile',
                  style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.secondary),
                ),
              ],
            ),
          ),
        if (showSuggestions)
          Container(
            margin: const EdgeInsets.only(top: 5),
            constraints: const BoxConstraints(maxHeight: 190),
            decoration: BoxDecoration(
              color: AppPalette.surface,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: AppPalette.border),
            ),
            child: matches.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 13),
                    child: Row(
                      children: [
                        const Icon(Icons.search_off_rounded, size: 18, color: AppPalette.gold),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            emptyText,
                            style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary),
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    itemCount: matches.length,
                    separatorBuilder: (_, __) => const Divider(height: 1, indent: 13, endIndent: 13, color: AppPalette.border),
                    itemBuilder: (context, index) {
                      final member = matches[index];
                      return ListTile(
                        dense: true,
                        leading: const CircleAvatar(
                          radius: 17,
                          backgroundColor: AppPalette.champagne,
                          child: Icon(Icons.person_outline_rounded, size: 18, color: AppPalette.maroon),
                        ),
                        title: Text(member.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: AppPalette.ink)),
                        subtitle: member.mobileNumber.isEmpty
                            ? null
                            : Text(member.mobileNumber, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.secondary)),
                        trailing: const Icon(Icons.north_west_rounded, size: 16, color: AppPalette.gold),
                        onTap: () {
                          controller.text = member.label;
                          onPick(member);
                          setState(() {});
                        },
                      );
                    },
                  ),
          ),
        if (query.isNotEmpty && selectedUserId == null && matches.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 5, left: 3),
            child: Text(
              'You can still save this name without linking a member profile.',
              style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.secondary),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: AppPalette.border, borderRadius: BorderRadius.circular(5)))),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(child: Text(_isEdit ? 'Edit Story' : 'Add Success Story', style: Theme.of(context).textTheme.titleLarge)),
              IconButton(onPressed: () => Navigator.of(context).pop(false), icon: const Icon(Icons.close)),
            ]),
            const SizedBox(height: 10),
            _buildPicker(
              controller: _husbandController,
              label: "Husband's Name *",
              source: _maleUsers,
              selectedUserId: _husbandUserId,
              onPick: (option) => setState(() => _husbandUserId = option?.userId),
              emptyText: 'No male members found.',
            ),
            const SizedBox(height: 10),
            _buildPicker(
              controller: _wifeController,
              label: "Wife's Name *",
              source: _femaleUsers,
              selectedUserId: _wifeUserId,
              onPick: (option) => setState(() => _wifeUserId = option?.userId),
              emptyText: 'No female members found.',
            ),
            const SizedBox(height: 10),
            InkWell(
              onTap: _pickDate,
              child: InputDecorator(
                decoration: const InputDecoration(labelText: 'Wedding Date *'),
                child: Text(_marriedOn == null ? 'Select the wedding date' : '${_marriedOn!.day}/${_marriedOn!.month}/${_marriedOn!.year}'),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _messageController,
              minLines: 4,
              maxLines: 8,
              maxLength: 600,
              inputFormatters: [LengthLimitingTextInputFormatter(600)],
              decoration: const InputDecoration(labelText: 'Their Story (10–600 characters) *', hintText: 'Share their beautiful journey…'),
            ),
            if (_isEdit) ...[
              const SizedBox(height: 10),
              Row(children: [
                const Text('Published (visible on homepage)', style: TextStyle(fontWeight: FontWeight.w600)),
                const Spacer(),
                Switch(value: _isPublished, activeColor: AppPalette.darkMaroon, onChanged: (v) => setState(() => _isPublished = v)),
              ]),
              if (_publishNoteVisible)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text('Publishing will mark both members as married and email them.', style: TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: Color(0xFF8A6A2F))),
                ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: AppPalette.error, fontSize: 12)),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppPalette.champagne))
                    : Text(_isEdit ? 'Save Changes' : 'Create Story'),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

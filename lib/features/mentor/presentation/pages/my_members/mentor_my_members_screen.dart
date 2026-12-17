import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../../../core/notifications/push_notification_router.dart';
import '../../../../../core/errors/friendly_error_message.dart';

/// Mirrors MentorMyMembersPage.tsx: the mentor's assigned members, with a
/// read-only full profile view, a share-to-colleague action, and (for
/// approved members only) a read-only chat monitor.
class MentorMyMembersScreen extends StatefulWidget {
  const MentorMyMembersScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<MentorMyMembersScreen> createState() => MentorMyMembersScreenState();
}

const _statusLabels = <String, String>{
  'Pending': 'Pending',
  'SubmittedForReview': 'Under Review',
  'Approved': 'Approved',
  'Rejected': 'Rejected',
};

const _statusColors = <String, Color>{
  'Pending': Color(0xFFBF6A02),
  'SubmittedForReview': Color(0xFF5276A5),
  'Approved': Color(0xFF287A55),
  'Rejected': AppPalette.error,
};

class MentorMyMembersScreenState extends State<MentorMyMembersScreen> with WidgetsBindingObserver {
  bool _loading = true;
  bool _refreshing = false;
  String? _error;
  List<Map<String, dynamic>> _members = [];
  String _search = '';
  final Map<String, Uint8List> _avatars = {};

  @override
  void initState() {
    super.initState();
    load();
    WidgetsBinding.instance.addObserver(this);
    PushNotificationRouter.foregroundRefresh.addListener(_onForegroundPush);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    PushNotificationRouter.foregroundRefresh.removeListener(_onForegroundPush);
    super.dispose();
  }

  // Admin assigning a member to this mentor (or the mentor's own "new member"
  // actions) now sends a push - reload the list live instead of waiting for a
  // manual pull, mirroring the same fix on the member's Interests screen.
  void _onForegroundPush() {
    final type = PushNotificationRouter.foregroundRefresh.value?.toLowerCase();
    if (type == null || !type.startsWith('newmember')) return;
    load(silent: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) load(silent: true);
  }

  /// Alias so the shell's top-bar refresh button can call the same method
  /// name on every mentor page.
  Future<void> refresh() => load();

  Future<void> load({bool silent = false}) async {
    if (silent && _refreshing) return;
    if (silent) { _refreshing = true; } else { setState(() { _loading = true; _error = null; }); }
    try {
      final r = await widget.apiClient.get('/mentor/created-profiles', authenticated: true);
      final raw = r['data'];
      _members = raw is List ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
      for (final m in _members) {
        final id = m['id']?.toString();
        if (id == null || id.isEmpty || id == '00000000-0000-0000-0000-000000000000') continue;
        widget.apiClient.getBytes('/mentor/profiles/$id/primary-photo', authenticated: true).then((bytes) {
          if (mounted && bytes.isNotEmpty) setState(() => _avatars[m['userId'].toString()] = bytes);
        }).catchError((_) {});
      }
    } catch (e) {
      if (!silent) _error = friendlyErrorMessage(e);
    } finally {
      if (silent) { _refreshing = false; } else if (mounted) { setState(() => _loading = false); }
      if (silent && mounted) setState(() {});
    }
  }

  List<Map<String, dynamic>> get _filtered {
    final q = _search.trim().toLowerCase();
    if (q.isEmpty) return _members;
    return _members.where((m) {
      final text = '${m['firstName'] ?? ''} ${m['lastName'] ?? ''} ${m['cityName'] ?? ''} ${m['profession'] ?? ''}'.toLowerCase();
      return text.contains(q);
    }).toList();
  }

  void _openProfile(Map<String, dynamic> member) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => MentorMemberProfileScreen(apiClient: widget.apiClient, member: member),
    ));
  }

  void _openChats(Map<String, dynamic> member) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => MentorMemberChatsScreen(apiClient: widget.apiClient, member: member),
    ));
  }

  Future<void> _openShare(Map<String, dynamic> member) async {
    List<Map<String, dynamic>> colleagues = [];
    bool loading = true;
    bool fetchStarted = false;
    bool sharing = false;
    bool dialogClosed = false;
    String? error;
    String? selected;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (dialogContext, setDialogState) {
        if (!fetchStarted) {
          fetchStarted = true;
          widget.apiClient.get('/mentor/colleagues', authenticated: true).then((r) {
            final raw = r['data'];
            colleagues = raw is List ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
            loading = false;
            if (dialogClosed) return;
            setDialogState(() {});
          }).catchError((_) {
            loading = false;
            if (dialogClosed) return;
            setDialogState(() {});
          });
        }
        return AlertDialog(
          title: Text('Share ${member['firstName'] ?? ''}\'s profile'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (loading)
              const SizedBox(height: 48, child: Center(child: CircularProgressIndicator(color: AppPalette.maroon)))
            else if (colleagues.isEmpty)
              const Text('No other mentors available.')
            else
              DropdownButtonFormField<String>(
                value: selected,
                items: colleagues.map((c) => DropdownMenuItem(
                  value: c['userId'].toString(),
                  child: Text('${c['firstName'] ?? ''} ${c['lastName'] ?? ''}'.trim()),
                )).toList(),
                onChanged: (v) => setDialogState(() => selected = v),
                decoration: const InputDecoration(labelText: 'Select mentor'),
              ),
            if (error != null) Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(error!, style: const TextStyle(color: AppPalette.error, fontSize: 12)),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
            FilledButton(
              onPressed: selected == null || sharing ? null : () async {
                sharing = true;
                setDialogState(() {});
                try {
                  await widget.apiClient.post(
                    '/mentor/profiles/${member['userId']}/share',
                    body: {'toMentorUserId': selected},
                    authenticated: true,
                  );
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('${member['firstName'] ?? ''}\'s profile shared.')),
                    );
                  }
                } catch (e) {
                  sharing = false;
                  if (dialogClosed) return;
                  error = friendlyErrorMessage(e);
                  setDialogState(() {});
                }
              },
              child: sharing
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Share'),
            ),
          ],
        );
      }),
    );
    dialogClosed = true;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator(color: AppPalette.maroon));
    return RefreshIndicator(
      color: AppPalette.maroon,
      onRefresh: load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Search members by name...',
              filled: true,
              fillColor: AppPalette.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppPalette.border)),
            ),
            onChanged: (v) => setState(() => _search = v),
          ),
          const SizedBox(height: 14),
          if (_error != null) Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(_error!, style: const TextStyle(color: AppPalette.error)),
          ),
          Text('${_filtered.length} member${_filtered.length == 1 ? '' : 's'}', style: const TextStyle(fontFamily: 'sans-serif', color: AppPalette.secondary, fontSize: 12)),
          const SizedBox(height: 10),
          if (_filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(child: Column(children: [
                const Icon(Icons.groups_outlined, size: 32, color: AppPalette.secondary),
                const SizedBox(height: 10),
                Text(_search.isEmpty ? 'No members yet' : 'No matching members', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                const Text('Admin will assign members once your request is processed.', style: TextStyle(fontFamily: 'sans-serif', color: AppPalette.secondary, fontSize: 12), textAlign: TextAlign.center),
              ])),
            )
          else ..._filtered.map((m) {
            final status = m['approvalStatus']?.toString() ?? 'Pending';
            final avatar = _avatars[m['userId'].toString()];
            return Card(
              key: ValueKey(m['userId']),
              margin: const EdgeInsets.only(bottom: 10),
              color: AppPalette.surface,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: AppPalette.border)),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: const Color(0xFFE8C98A),
                      foregroundColor: const Color(0xFF4D1023),
                      backgroundImage: avatar == null ? null : MemoryImage(avatar),
                      child: avatar == null ? Text((m['firstName']?.toString().isNotEmpty ?? false) ? m['firstName'].toString()[0].toUpperCase() : '?') : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${m['firstName'] ?? ''} ${m['lastName'] ?? ''}'.trim(), style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(m['email']?.toString().isNotEmpty == true ? m['email'].toString() : 'Email: Not provided', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary)),
                    ])),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: (_statusColors[status] ?? AppPalette.secondary).withValues(alpha: .12), borderRadius: BorderRadius.circular(7)),
                      child: Text(_statusLabels[status] ?? status, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _statusColors[status] ?? AppPalette.secondary)),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(child: OutlinedButton.icon(onPressed: () => _openProfile(m), icon: const Icon(Icons.visibility_outlined, size: 15), label: const Text('View'))),
                    const SizedBox(width: 8),
                    Expanded(child: OutlinedButton.icon(onPressed: () => _openShare(m), icon: const Icon(Icons.share_outlined, size: 15), label: const Text('Share'))),
                    if (status == 'Approved') ...[
                      const SizedBox(width: 8),
                      Expanded(child: OutlinedButton.icon(onPressed: () => _openChats(m), icon: const Icon(Icons.message_outlined, size: 15), label: const Text('Chats'))),
                    ],
                  ]),
                ]),
              ),
            );
          }),
        ],
      ),
    );
  }
}

/// Read-only full profile view for one member, mirroring the "mm-profile-modal"
/// fields from MentorMyMembersPage.tsx (GET /mentor/profiles/{profileId}).
class MentorMemberProfileScreen extends StatefulWidget {
  const MentorMemberProfileScreen({super.key, required this.apiClient, required this.member});
  final ApiClient apiClient;
  final Map<String, dynamic> member;

  @override
  State<MentorMemberProfileScreen> createState() => _MentorMemberProfileScreenState();
}

class _MentorMemberProfileScreenState extends State<MentorMemberProfileScreen> {
  bool _loading = true;
  Map<String, dynamic>? _profile;
  List<Map<String, dynamic>> _relativeContacts = [];
  final Map<String, Uint8List> _photos = {};
  String? _primaryPhotoId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = widget.member['id']?.toString();
    final hasProfileId = id != null && id.isNotEmpty && id != '00000000-0000-0000-0000-000000000000';
    if (!hasProfileId) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final r = await widget.apiClient.get('/mentor/profiles/$id', authenticated: true);
      final data = r['data'];
      if (data is Map) {
        _profile = data['profile'] is Map ? Map<String, dynamic>.from(data['profile']) : null;
        final contacts = data['relativeContacts'];
        _relativeContacts = contacts is List ? contacts.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
        final photos = data['photos'];
        if (photos is List) {
          for (final p in photos.whereType<Map>()) {
            final photoId = p['id']?.toString();
            if (photoId == null) continue;
            if (p['isPrimary'] == true) _primaryPhotoId = photoId;
            widget.apiClient.getBytes('/mentor/profiles/$id/photos/$photoId/content', authenticated: true).then((bytes) {
              if (mounted && bytes.isNotEmpty) setState(() => _photos[photoId] = bytes);
            }).catchError((_) {});
          }
        }
      }
    } catch (_) {
      // Fall back to the summary fields already on widget.member.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _group(String title, List<List<String?>> fields) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: AppPalette.darkMaroon)),
      const SizedBox(height: 8),
      ...fields.map((f) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 2, child: Text(f[0] ?? '', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.secondary))),
          Expanded(flex: 3, child: Text((f[1]?.isNotEmpty ?? false) ? f[1]! : 'Not provided', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
        ]),
      )),
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final m = widget.member;
    final p = _profile;
    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: AppBar(
        backgroundColor: AppPalette.surface,
        foregroundColor: AppPalette.darkMaroon,
        title: Text('${m['firstName'] ?? ''} ${m['lastName'] ?? ''}'.trim()),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppPalette.maroon))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_photos.isNotEmpty)
                  SizedBox(
                    height: 110,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: _photos.entries.map((e) => Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Stack(children: [
                            Image.memory(e.value, width: 110, height: 110, fit: BoxFit.cover),
                            if (e.key == _primaryPhotoId) Positioned(
                              bottom: 4, left: 4,
                              child: Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)), child: const Text('Primary', style: TextStyle(color: Colors.white, fontSize: 9))),
                            ),
                          ]),
                        ),
                      )).toList(),
                    ),
                  ),
                if (_photos.isEmpty) const Padding(padding: EdgeInsets.only(bottom: 10), child: Text('No profile photos', style: TextStyle(color: AppPalette.secondary))),
                const SizedBox(height: 16),
                _group('Personal Information', [
                  ['First Name', p?['firstName']?.toString() ?? m['firstName']?.toString()],
                  ['Last Name', p?['lastName']?.toString() ?? m['lastName']?.toString()],
                  ['Email', m['email']?.toString()],
                  ['Date of Birth', p?['dateOfBirth']?.toString() ?? m['dateOfBirth']?.toString()],
                  ['Gender', p?['gender']?.toString() ?? m['gender']?.toString()],
                  ['Marital Status', p?['maritalStatus']?.toString()],
                  ['Mother Tongue', p?['motherTongue']?.toString()],
                  ['Religion', p?['religionName']?.toString()],
                  ['Caste', p?['casteName']?.toString()],
                  ['Community', p?['community']?.toString()],
                  ['Height', p?['heightFeet'] != null ? '${p?['heightFeet']} ft ${p?['heightInches'] ?? 0} in' : null],
                  ['Weight', p?['weight']?.toString()],
                ]),
                _group('Education & Career', [
                  ['Education Level', p?['qualification']?.toString()],
                  ['Specialization', p?['education']?.toString() ?? m['education']?.toString()],
                  ['Occupation', p?['profession']?.toString() ?? m['profession']?.toString()],
                  ['Yearly Income', p?['yearlyIncome']?.toString()],
                ]),
                _group('Family Information', [
                  ['Father Name', p?['fatherName']?.toString()],
                  ['Mother Name', p?['motherName']?.toString()],
                  ['Brothers', p?['brother']?.toString()],
                  ['Sisters', p?['sister']?.toString()],
                ]),
                _group('Location & Residence', [
                  ['Country', p?['countryName']?.toString()],
                  ['State', p?['stateName']?.toString()],
                  ['City', p?['cityName']?.toString() ?? m['cityName']?.toString()],
                  ['Native Place', p?['nativePlace']?.toString()],
                ]),
                _group('About', [
                  ['About me', p?['aboutMe']?.toString() ?? m['aboutMe']?.toString()],
                ]),
                // Read-only: only Admin can approve/reject a profile. This is
                // here so a mentor can see why a member's profile was
                // rejected and guide them, not to act on it here.
                _group('Profile & Review Details', [
                  ['Approval Status', p?['approvalStatus']?.toString() ?? m['approvalStatus']?.toString()],
                  ['Rejection Reason', p?['rejectionReason']?.toString() ?? m['rejectionReason']?.toString()],
                ]),
                Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Relative Contacts', style: TextStyle(fontWeight: FontWeight.w700, color: AppPalette.darkMaroon)),
                    const SizedBox(height: 8),
                    if (_relativeContacts.isEmpty) const Text('Not provided', style: TextStyle(color: AppPalette.secondary))
                    else ..._relativeContacts.map((c) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text('${c['relationshipWithUser'] ?? ''}: ${c['name'] ?? ''} · ${c['phoneNumber'] ?? ''} · ${c['cityName'] ?? ''}', style: const TextStyle(fontSize: 13)),
                    )),
                  ]),
                ),
              ],
            ),
    );
  }
}

/// Read-only chat monitor: the mentor can see a member's conversations and
/// messages, but never send one. Mirrors the "mm-chat-modal" in
/// MentorMyMembersPage.tsx.
class MentorMemberChatsScreen extends StatefulWidget {
  const MentorMemberChatsScreen({super.key, required this.apiClient, required this.member});
  final ApiClient apiClient;
  final Map<String, dynamic> member;

  @override
  State<MentorMemberChatsScreen> createState() => _MentorMemberChatsScreenState();
}

class _MentorMemberChatsScreenState extends State<MentorMemberChatsScreen> {
  bool _loading = true;
  List<Map<String, dynamic>> _conversations = [];
  Map<String, dynamic>? _activeConv;
  bool _messagesLoading = false;
  List<Map<String, dynamic>> _messages = [];

  @override
  void initState() {
    super.initState();
    _loadConversations();
  }

  Future<void> _loadConversations() async {
    setState(() => _loading = true);
    try {
      final r = await widget.apiClient.get('/mentor/members/${widget.member['userId']}/conversations', authenticated: true);
      final raw = r['data'];
      _conversations = raw is List ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
    } catch (_) {
      _conversations = [];
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openConversation(Map<String, dynamic> conv) async {
    setState(() { _activeConv = conv; _messagesLoading = true; _messages = []; });
    try {
      final r = await widget.apiClient.get(
        '/mentor/members/${widget.member['userId']}/conversations/${conv['id']}/messages?take=50',
        authenticated: true,
      );
      final raw = r['data'];
      _messages = raw is List ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
    } catch (_) {
      _messages = [];
    } finally {
      if (mounted) setState(() => _messagesLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final member = widget.member;
    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: AppBar(
        backgroundColor: AppPalette.surface,
        foregroundColor: AppPalette.darkMaroon,
        title: Text('${member['firstName'] ?? ''}\'s Conversations'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppPalette.maroon))
          : _activeConv == null
              ? _conversations.isEmpty
                  ? const Center(child: Text('No conversations yet.', style: TextStyle(color: AppPalette.secondary)))
                  : ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: _conversations.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final c = _conversations[i];
                        return ListTile(
                          tileColor: AppPalette.surface,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: AppPalette.border)),
                          title: Text(c['otherUserName']?.toString() ?? ''),
                          subtitle: Text(c['lastMessage']?.toString() ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
                          onTap: () => _openConversation(c),
                        );
                      },
                    )
              : Column(children: [
                  ListTile(
                    leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => setState(() => _activeConv = null)),
                    title: Text(_activeConv!['otherUserName']?.toString() ?? ''),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: _messagesLoading
                        ? const Center(child: CircularProgressIndicator(color: AppPalette.maroon))
                        : _messages.isEmpty
                            ? const Center(child: Text('No messages in this conversation.', style: TextStyle(color: AppPalette.secondary)))
                            : ListView.builder(
                                padding: const EdgeInsets.all(14),
                                itemCount: _messages.length,
                                itemBuilder: (_, i) {
                                  final msg = _messages[i];
                                  final fromMember = msg['senderUserId']?.toString() == member['userId']?.toString();
                                  return Align(
                                    alignment: fromMember ? Alignment.centerLeft : Alignment.centerRight,
                                    child: Container(
                                      margin: const EdgeInsets.symmetric(vertical: 4),
                                      padding: const EdgeInsets.all(10),
                                      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .7),
                                      decoration: BoxDecoration(
                                        color: fromMember ? AppPalette.champagne.withValues(alpha: .5) : AppPalette.surface,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: AppPalette.border),
                                      ),
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Text(msg['senderUserName']?.toString() ?? '', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppPalette.secondary)),
                                        const SizedBox(height: 2),
                                        Text(msg['content']?.toString() ?? ''),
                                      ]),
                                    ),
                                  );
                                },
                              ),
                  ),
                ]),
    );
  }
}

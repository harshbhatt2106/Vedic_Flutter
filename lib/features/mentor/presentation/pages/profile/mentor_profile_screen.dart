import 'package:flutter/material.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../../../core/widgets/brand_app_bar.dart';
import '../../../../../core/errors/friendly_error_message.dart';

/// Mirrors MentorProfilePage.tsx (which just embeds AccountSettingsPage):
/// name + password are editable here; email/username/mobile are shown
/// read-only, matching the fields the Mentor dashboard already surfaces.
/// Opened by tapping the avatar/name on the Mentor dashboard.
class MentorProfileScreen extends StatefulWidget {
  const MentorProfileScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<MentorProfileScreen> createState() => _MentorProfileScreenState();
}

class _MentorProfileScreenState extends State<MentorProfileScreen> {
  bool _loading = true;
  String? _loadError;

  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _username = TextEditingController();
  String _email = '';
  String _mobile = '';

  bool _nameSaving = false;
  String? _nameNotice;

  bool _usernameAvailable = false;
  bool _checkingUsername = false;
  bool _usernameSaving = false;
  String? _usernameNotice;
  bool _usernameNoticeIsError = false;

  final _currentPassword = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _showCurrent = false, _showNew = false, _showConfirm = false;
  bool _passwordSaving = false;
  String? _passwordNotice;
  bool _passwordNoticeIsError = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _username.dispose();
    _currentPassword.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _loadError = null; });
    try {
      final r = await widget.apiClient.get('/account', authenticated: true);
      final d = r['data'];
      if (d is Map) {
        _firstName.text = d['firstName']?.toString() ?? '';
        _lastName.text = d['lastName']?.toString() ?? '';
        _username.text = d['userName']?.toString() ?? '';
        _email = d['email']?.toString() ?? '';
        _mobile = d['mobileNumber']?.toString() ?? '';
      }
    } catch (e) {
      _loadError = friendlyErrorMessage(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveName() async {
    if (_firstName.text.trim().isEmpty) {
      setState(() => _nameNotice = 'First name is required.');
      return;
    }
    setState(() { _nameSaving = true; _nameNotice = null; });
    try {
      await widget.apiClient.put(
        '/account/name',
        body: {
          'firstName': _firstName.text.trim(),
          'lastName': _lastName.text.trim().isEmpty ? null : _lastName.text.trim(),
        },
        authenticated: true,
      );
      if (!mounted) return;
      setState(() => _nameNotice = 'Name updated.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _nameNotice = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _nameSaving = false);
    }
  }

  Future<void> _checkUsername() async {
    final value = _username.text.trim();
    if (value.isEmpty) {
      setState(() { _usernameNotice = 'Enter a username first.'; _usernameNoticeIsError = true; });
      return;
    }
    setState(() { _checkingUsername = true; _usernameNotice = null; });
    try {
      final r = await widget.apiClient.get(
        '/account/username-availability?username=${Uri.encodeQueryComponent(value)}',
        authenticated: true,
      );
      final d = r['data'];
      final available = d is Map && d['available'] == true;
      if (!mounted) return;
      setState(() {
        _usernameAvailable = available;
        _usernameNotice = available ? 'Username is available.' : 'Username is not available.';
        _usernameNoticeIsError = !available;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { _usernameNotice = friendlyErrorMessage(e); _usernameNoticeIsError = true; });
    } finally {
      if (mounted) setState(() => _checkingUsername = false);
    }
  }

  Future<void> _saveUsername() async {
    if (!_usernameAvailable) {
      setState(() { _usernameNotice = 'Check that the username is available before saving.'; _usernameNoticeIsError = true; });
      return;
    }
    setState(() { _usernameSaving = true; _usernameNotice = null; });
    try {
      final r = await widget.apiClient.put(
        '/account/username',
        body: {'username': _username.text.trim()},
        authenticated: true,
      );
      final updated = (r['data'] is Map ? (r['data'] as Map)['username']?.toString() : null) ?? _username.text.trim();
      if (!mounted) return;
      setState(() {
        _username.text = updated;
        _usernameAvailable = false;
        _usernameNotice = 'Username updated.';
        _usernameNoticeIsError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { _usernameNotice = friendlyErrorMessage(e); _usernameNoticeIsError = true; });
    } finally {
      if (mounted) setState(() => _usernameSaving = false);
    }
  }

  Future<void> _savePassword() async {
    if (_currentPassword.text.isEmpty) {
      setState(() { _passwordNotice = 'Enter your current password.'; _passwordNoticeIsError = true; });
      return;
    }
    if (_newPassword.text.length < 8 || _newPassword.text.length > 128) {
      setState(() { _passwordNotice = 'New password must be 8-128 characters.'; _passwordNoticeIsError = true; });
      return;
    }
    if (_newPassword.text == _currentPassword.text) {
      setState(() { _passwordNotice = 'New password must be different from your current password.'; _passwordNoticeIsError = true; });
      return;
    }
    if (_newPassword.text != _confirmPassword.text) {
      setState(() { _passwordNotice = 'New password and confirmation do not match.'; _passwordNoticeIsError = true; });
      return;
    }
    setState(() { _passwordSaving = true; _passwordNotice = null; });
    try {
      await widget.apiClient.put(
        '/account/password',
        body: {'currentPassword': _currentPassword.text, 'newPassword': _newPassword.text},
        authenticated: true,
      );
      if (!mounted) return;
      setState(() {
        _passwordNotice = 'Password changed.';
        _passwordNoticeIsError = false;
        _currentPassword.clear();
        _newPassword.clear();
        _confirmPassword.clear();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { _passwordNotice = friendlyErrorMessage(e); _passwordNoticeIsError = true; });
    } finally {
      if (mounted) setState(() => _passwordSaving = false);
    }
  }

  Widget _readOnlyField(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary)),
      const SizedBox(height: 2),
      Text(value.isEmpty ? 'Not provided' : value, style: const TextStyle(fontWeight: FontWeight.w600)),
    ]),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: BrandAppBar(
        title: 'My Profile',
        icon: Icons.person_outline_rounded,
        actions: [IconButton(icon: const Icon(Icons.refresh_rounded), tooltip: 'Refresh', onPressed: _load)],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppPalette.maroon))
          : _loadError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.cloud_off_outlined, size: 38, color: AppPalette.error),
                      const SizedBox(height: 12),
                      Text(_loadError!, textAlign: TextAlign.center),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Try again')),
                    ]),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                  children: [
                    Card(
                      color: AppPalette.surface,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: AppPalette.border)),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Account Details', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                          const SizedBox(height: 12),
                          _readOnlyField('Email', _email),
                          _readOnlyField('Mobile number', _mobile),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      color: AppPalette.surface,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: AppPalette.border)),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Username', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _username,
                            onChanged: (_) => setState(() => _usernameAvailable = false),
                            decoration: const InputDecoration(prefixText: '@', labelText: 'Username', border: OutlineInputBorder()),
                          ),
                          if (_usernameNotice != null) Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(_usernameNotice!, style: TextStyle(fontSize: 12, color: _usernameNoticeIsError ? AppPalette.error : const Color(0xFF287A55))),
                          ),
                          const SizedBox(height: 12),
                          Row(children: [
                            Expanded(child: OutlinedButton(
                              onPressed: _checkingUsername ? null : _checkUsername,
                              child: Text(_checkingUsername ? 'Checking…' : 'Check availability'),
                            )),
                            const SizedBox(width: 10),
                            Expanded(child: FilledButton(
                              onPressed: !_usernameAvailable || _usernameSaving ? null : _saveUsername,
                              child: Text(_usernameSaving ? 'Saving…' : 'Update username'),
                            )),
                          ]),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      color: AppPalette.surface,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: AppPalette.border)),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Name', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _firstName,
                            decoration: const InputDecoration(labelText: 'First name', border: OutlineInputBorder()),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _lastName,
                            decoration: const InputDecoration(labelText: 'Last name', border: OutlineInputBorder()),
                          ),
                          if (_nameNotice != null) Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(_nameNotice!, style: TextStyle(fontSize: 12, color: _nameNotice == 'Name updated.' ? const Color(0xFF287A55) : AppPalette.error)),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: _nameSaving ? null : _saveName,
                              child: Text(_nameSaving ? 'Saving…' : 'Update name'),
                            ),
                          ),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      color: AppPalette.surface,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: AppPalette.border)),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Change Password', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _currentPassword,
                            obscureText: !_showCurrent,
                            decoration: InputDecoration(
                              labelText: 'Current password',
                              border: const OutlineInputBorder(),
                              suffixIcon: IconButton(
                                icon: Icon(_showCurrent ? Icons.visibility_off : Icons.visibility, size: 18),
                                onPressed: () => setState(() => _showCurrent = !_showCurrent),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _newPassword,
                            obscureText: !_showNew,
                            decoration: InputDecoration(
                              labelText: 'New password',
                              border: const OutlineInputBorder(),
                              suffixIcon: IconButton(
                                icon: Icon(_showNew ? Icons.visibility_off : Icons.visibility, size: 18),
                                onPressed: () => setState(() => _showNew = !_showNew),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _confirmPassword,
                            obscureText: !_showConfirm,
                            decoration: InputDecoration(
                              labelText: 'Confirm new password',
                              border: const OutlineInputBorder(),
                              suffixIcon: IconButton(
                                icon: Icon(_showConfirm ? Icons.visibility_off : Icons.visibility, size: 18),
                                onPressed: () => setState(() => _showConfirm = !_showConfirm),
                              ),
                            ),
                          ),
                          if (_passwordNotice != null) Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(_passwordNotice!, style: TextStyle(fontSize: 12, color: _passwordNoticeIsError ? AppPalette.error : const Color(0xFF287A55))),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: _passwordSaving ? null : _savePassword,
                              child: Text(_passwordSaving ? 'Saving…' : 'Update password'),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ],
                ),
    );
  }
}

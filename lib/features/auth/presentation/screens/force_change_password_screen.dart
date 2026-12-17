import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_client.dart';
import '../../data/models/auth_models.dart';
import '../widgets/auth_heritage_layout.dart';
import '../widgets/auth_text_field.dart';
import '../../../../core/errors/friendly_error_message.dart';

/// Shown instead of the role dashboard when [AuthSession.mustChangePassword]
/// is true (set at mentor creation, since their temporary password used to
/// be derivable from publicly-visible data). The backend blocks every other
/// endpoint until the password is actually changed - this screen is only the
/// convenience path to get there, not the security boundary itself.
class ForceChangePasswordScreen extends StatefulWidget {
  const ForceChangePasswordScreen({
    super.key,
    required this.apiClient,
    required this.session,
    required this.onChanged,
  });

  final ApiClient apiClient;
  final AuthSession session;
  final void Function(AuthSession updated) onChanged;

  @override
  State<ForceChangePasswordScreen> createState() =>
      _ForceChangePasswordScreenState();
}

class _ForceChangePasswordScreenState
    extends State<ForceChangePasswordScreen> {
  final _currentPassword = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _currentPassword.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    FocusScope.of(context).unfocus();

    if (_currentPassword.text.isEmpty) {
      setState(() => _error = 'Enter your temporary password.');
      return;
    }
    if (_newPassword.text.length < 8 || _newPassword.text.length > 128) {
      setState(() => _error = 'New password must be 8-128 characters.');
      return;
    }
    if (_newPassword.text == _currentPassword.text) {
      setState(() => _error =
          'New password must be different from your temporary password.');
      return;
    }
    if (_newPassword.text != _confirmPassword.text) {
      setState(() => _error = 'New password and confirmation do not match.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.apiClient.put(
        '/account/password',
        body: {
          'currentPassword': _currentPassword.text,
          'newPassword': _newPassword.text,
        },
        authenticated: true,
      );
      if (!mounted) return;
      widget.onChanged(widget.session.copyWith(mustChangePassword: false));
    } catch (e) {
      if (!mounted) return;
      setState(
          () => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.background,
      body: SafeArea(
        child: AuthHeritageLayout(
          eyebrow: 'Security step',
          title: 'Set a new password',
          subtitle:
              "You're signing in with a temporary password. Please set your own before continuing.",
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.red.withOpacity(0.3)),
                  ),
                  child: Text(_error!,
                      style: const TextStyle(color: Colors.red)),
                ),
                const SizedBox(height: 16),
              ],
              AuthTextField(
                controller: _currentPassword,
                label: 'TEMPORARY PASSWORD',
                hint: 'Password from SMS/email',
                prefixIcon: Icons.lock_outline,
                obscureText: true,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),
              AuthTextField(
                controller: _newPassword,
                label: 'NEW PASSWORD',
                hint: 'At least 8 characters',
                prefixIcon: Icons.lock_outline,
                obscureText: true,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),
              AuthTextField(
                controller: _confirmPassword,
                label: 'CONFIRM NEW PASSWORD',
                hint: 'Re-enter new password',
                prefixIcon: Icons.lock_outline,
                obscureText: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loading ? null : _submit,
                  child: _loading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppPalette.champagne))
                      : const Text('SET NEW PASSWORD'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

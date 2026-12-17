import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_client.dart';
import '../../../admin/presentation/pages/shell/admin_shell_screen.dart';
import '../../../advertiser/presentation/pages/advertiser_shell_screen.dart';
import '../../../mentor/presentation/pages/shell/mentor_shell_screen.dart';
import '../../../user/presentation/pages/user_panel_shell.dart';
import '../../data/models/auth_models.dart';
import '../../data/repositories/auth_repository.dart';
import 'force_change_password_screen.dart';
import 'login_screen.dart';

class AuthRoleLandingScreen extends StatefulWidget {
  const AuthRoleLandingScreen({
    super.key,
    required this.repository,
    required this.apiClient,
    required this.session,
  });

  final AuthRepository repository;
  final ApiClient apiClient;
  final AuthSession session;

  @override
  State<AuthRoleLandingScreen> createState() => _AuthRoleLandingScreenState();
}

class _AuthRoleLandingScreenState extends State<AuthRoleLandingScreen> {
  late AuthSession session = widget.session;
  AuthRepository get repository => widget.repository;
  ApiClient get apiClient => widget.apiClient;

  Future<void> _signOut(BuildContext context) async {
    try {
      await repository.logout();
    } catch (_) {/* Account may already be deactivated or deleted. */}
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
          builder: (_) =>
              LoginScreen(repository: repository, apiClient: apiClient)),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (session.mustChangePassword) {
      return ForceChangePasswordScreen(
        apiClient: apiClient,
        session: session,
        onChanged: (updated) => setState(() => session = updated),
      );
    }

    if (session.role == 'User') {
      return UserPanelShell(
        apiClient: apiClient,
        session: session,
        onSignOut: () => _signOut(context),
      );
    }

    if (session.role == 'Admin') {
      return AdminShellScreen(
        apiClient: apiClient,
        session: session,
        onSignOut: () => _signOut(context),
      );
    }

    if (session.role == 'Mentor') {
      return MentorShellScreen(
        apiClient: apiClient,
        session: session,
        onSignOut: () => _signOut(context),
      );
    }

    if (session.role == 'Advertiser') {
      return AdvertiserShellScreen(
        apiClient: apiClient,
        session: session,
        onSignOut: () => _signOut(context),
      );
    }

    return Scaffold(
      backgroundColor: AppPalette.background,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.verified_user_outlined,
                    size: 52, color: AppPalette.gold),
                const SizedBox(height: 22),
                Text('Welcome, ${session.userName}',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 10),
                Text('You are securely signed in as ${session.role}.',
                    textAlign: TextAlign.center),
                const SizedBox(height: 28),
                const Text('Unsupported account role',
                    style:
                        TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),
                const Text(
                    'This account role is not supported in this app yet. Please contact support for assistance.',
                    textAlign: TextAlign.center),
                const SizedBox(height: 28),
                OutlinedButton(
                    onPressed: () => _signOut(context),
                    child: const Text('Sign out')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

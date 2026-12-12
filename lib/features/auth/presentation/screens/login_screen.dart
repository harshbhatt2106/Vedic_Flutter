import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/api/api_client.dart';
import '../../data/repositories/auth_repository.dart';
import '../../domain/auth_validation.dart';
import '../widgets/login_brand_header.dart';
import '../widgets/auth_feedback.dart';
import '../widgets/auth_text_field.dart';
import 'auth_role_landing_screen.dart';
import 'family_registration_screen.dart';
import 'forgot_password_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.repository, required this.apiClient});
  final AuthRepository repository;
  final ApiClient apiClient;
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _identifier = TextEditingController(), _password = TextEditingController();
  String? _identifierError, _passwordError, _error;
  bool _showPassword = false, _rememberMe = false, _loading = false;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (_loading) return;
    final identifierError = AuthValidation.loginIdentifier(_identifier.text);
    final passwordError = AuthValidation.loginPassword(_password.text);
    setState(() {
      _identifierError = identifierError;
      _passwordError = passwordError;
      _error = null;
    });
    if (identifierError != null || passwordError != null) return;

    setState(() => _loading = true);
    try {
      final session = await widget.repository.login(
        identifier: _identifier.text.trim(),
        password: _password.text,
        rememberMe: _rememberMe,
      );
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => AuthRoleLandingScreen(
            repository: widget.repository,
            apiClient: widget.apiClient,
            session: session,
          ),
        ),
        (_) => false,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _describeError(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _describeError(Object error) {
    if (error is ApiException) {
      switch (error.kind) {
        case ApiFailureKind.timeout:
          return 'The request took too long. Please try again.';
        case ApiFailureKind.connectivity:
          return "We couldn't connect to VedicVivah. Please check your internet connection and try again.";
        case ApiFailureKind.server:
          return error.message;
      }
    }
    // AuthApiService surfaces validation and authentication messages from
    // the backend as FormatException. Keep those messages visible to users.
    if (error is FormatException && error.message.trim().isNotEmpty) {
      return error.message;
    }
    return 'Unable to sign in. Please try again.';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.background,
      body: Stack(
        children: [
          const Positioned(top: -105, right: -95, child: _LoginOrnament(size: 270)),
          const Positioned(bottom: -145, left: -115, child: _LoginOrnament(size: 310)),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 390;
                return Center(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 16 : 22,
                      vertical: 24,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: .97, end: 1),
                        duration: const Duration(milliseconds: 520),
                        curve: Curves.easeOutCubic,
                        builder: (context, scale, child) => Opacity(
                          opacity: ((scale - .97) / .03).clamp(0.0, 1.0).toDouble(),
                          child: Transform.scale(scale: scale, child: child),
                        ),
                        child: Container(
                          padding: EdgeInsets.all(compact ? 19 : 27),
                          decoration: BoxDecoration(
                            color: AppPalette.surface,
                            borderRadius: BorderRadius.circular(25),
                            border: Border.all(color: AppPalette.gold.withValues(alpha: .28)),
                            boxShadow: [
                              BoxShadow(
                                color: AppPalette.darkMaroon.withValues(alpha: .075),
                                blurRadius: 38,
                                offset: const Offset(0, 17),
                              ),
                            ],
                          ),
                          child: AutofillGroup(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const LoginBrandHeader(
                                  eyebrow: 'A trusted matrimonial space',
                                  title: 'Welcome back.\nYour journey awaits.',
                                  subtitle: 'Sign in to continue building a meaningful connection, with the values of tradition and the confidence of a trusted community.',
                                ),
                                if (_error != null) ...[
                                  AuthFeedback(message: _error!),
                                  const SizedBox(height: 16),
                                ],
                                AuthTextField(
                                  controller: _identifier,
                                  label: 'EMAIL OR MOBILE NUMBER',
                                  hint: 'Enter your email or mobile number',
                                  prefixIcon: Icons.person_outline_rounded,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  autofillHints: const [AutofillHints.username],
                                  errorText: _identifierError,
                                  onChanged: (_) => setState(() {
                                    _identifierError = null;
                                    _error = null;
                                  }),
                                ),
                                const SizedBox(height: 15),
                                AuthTextField(
                                  controller: _password,
                                  label: 'PASSWORD',
                                  hint: 'Enter your password',
                                  prefixIcon: Icons.lock_outline_rounded,
                                  obscureText: !_showPassword,
                                  textInputAction: TextInputAction.done,
                                  autofillHints: const [AutofillHints.password],
                                  errorText: _passwordError,
                                  onSubmitted: (_) => _submit(),
                                  onChanged: (_) => setState(() {
                                    _passwordError = null;
                                    _error = null;
                                  }),
                                  suffix: IconButton(
                                    tooltip: _showPassword ? 'Hide password' : 'Show password',
                                    onPressed: () => setState(() => _showPassword = !_showPassword),
                                    icon: Icon(
                                      _showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                      color: AppPalette.secondary,
                                      size: 20,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    Expanded(
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(8),
                                        onTap: _loading ? null : () => setState(() => _rememberMe = !_rememberMe),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            SizedBox(
                                              width: 28,
                                              height: 28,
                                              child: Checkbox(
                                                value: _rememberMe,
                                                activeColor: AppPalette.maroon,
                                                side: const BorderSide(color: AppPalette.gold),
                                                onChanged: _loading ? null : (value) => setState(() => _rememberMe = value ?? false),
                                              ),
                                            ),
                                            const SizedBox(width: 5),
                                            const Flexible(
                                              child: Text(
                                                'Keep me signed in',
                                                style: TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.secondary),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: _loading
                                          ? null
                                          : () => Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (_) => ForgotPasswordScreen(
                                                    repository: widget.repository,
                                                    apiClient: widget.apiClient,
                                                  ),
                                                ),
                                              ),
                                      child: const Text('Forgot password?', style: TextStyle(fontSize: 12)),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 13),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton(
                                    onPressed: _loading ? null : _submit,
                                    child: _loading
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(strokeWidth: 2, color: AppPalette.champagne),
                                          )
                                        : const Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Text('SIGN IN SECURELY'),
                                              SizedBox(width: 10),
                                              Icon(Icons.arrow_forward_rounded, size: 18),
                                            ],
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 21),
                                Center(
                                  child: Wrap(
                                    alignment: WrapAlignment.center,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      const Text(
                                        'New to VedicVivah? ',
                                        style: TextStyle(fontFamily: 'sans-serif', color: AppPalette.secondary, fontSize: 13),
                                      ),
                                      GestureDetector(
                                        onTap: _loading
                                            ? null
                                            : () => Navigator.of(context).push(
                                                  MaterialPageRoute(
                                                    builder: (_) => FamilyRegistrationScreen(
                                                      repository: widget.repository,
                                                      apiClient: widget.apiClient,
                                                    ),
                                                  ),
                                                ),
                                        child: const Text(
                                          'Create your account',
                                          style: TextStyle(fontFamily: 'sans-serif', color: AppPalette.maroon, fontSize: 13, fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Row(
                                  children: [
                                    Expanded(child: Container(height: 1, color: AppPalette.border)),
                                    const Padding(
                                      padding: EdgeInsets.symmetric(horizontal: 12),
                                      child: Icon(Icons.shield_outlined, size: 15, color: AppPalette.gold),
                                    ),
                                    Expanded(child: Container(height: 1, color: AppPalette.border)),
                                  ],
                                ),
                                const SizedBox(height: 11),
                                const Center(
                                  child: Text(
                                    'YOUR PERSONAL DETAILS ARE HANDLED WITH CARE',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontFamily: 'sans-serif', fontSize: 9, letterSpacing: 1.05, color: AppPalette.secondary),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginOrnament extends StatefulWidget {
  const _LoginOrnament({required this.size});
  final double size;

  @override
  State<_LoginOrnament> createState() => _LoginOrnamentState();
}

class _LoginOrnamentState extends State<_LoginOrnament>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rotation = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 32),
  )..repeat();

  @override
  void dispose() {
    _rotation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RotationTransition(
          turns: _rotation,
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppPalette.gold.withValues(alpha: .16)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(13),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: AppPalette.gold.withValues(alpha: .10)),
                        ),
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.topCenter,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: AppPalette.gold,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

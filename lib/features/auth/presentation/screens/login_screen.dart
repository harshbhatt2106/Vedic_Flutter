import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/brand_mark.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/utils/device_sim_check.dart';
import '../../data/repositories/auth_repository.dart';
import '../../domain/auth_validation.dart';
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
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();

  String? _identifierError;
  String? _passwordError;
  String? _serverError;
  bool _showPassword = false;
  bool _rememberMe = false;
  bool _loading = false;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    FocusScope.of(context).unfocus();

    final identifierError = AuthValidation.loginIdentifier(_identifier.text);
    final passwordError = AuthValidation.loginPassword(_password.text);
    setState(() {
      _identifierError = identifierError;
      _passwordError = passwordError;
      _serverError = null;
    });
    if (identifierError != null || passwordError != null) {
      if (identifierError != null) {
        return;
      }
      _passwordFocus.requestFocus();
      return;
    }

    setState(() => _loading = true);
    // Same best-effort check as registration: only applies when the
    // identifier typed is actually in mobile-number shape (not an email or
    // username, which this check has no way to compare against the SIM) -
    // blocks only on a confirmed mismatch, never on an inconclusive read.
    final typedIdentifier = _identifier.text.trim();
    if (RegExp(r'^\d{10}$').hasMatch(typedIdentifier)) {
      final simMatch = await DeviceSimCheck.matches(typedIdentifier);
      if (simMatch == SimMatchResult.mismatch) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _serverError = 'This mobile number is not active on this phone. Please log in with the mobile number, username, or email that belongs to this account.';
        });
        return;
      }
    }
    try {
      final session = await widget.repository.login(
        identifier: _identifier.text.trim(),
        password: _password.text,
        rememberMe: _rememberMe,
      );
      if (!mounted) return;
      TextInput.finishAutofillContext();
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
      setState(() => _serverError = _describeError(error));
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
          return "We couldn't connect to VedicVivah. Check your internet connection and try again.";
        case ApiFailureKind.server:
          return error.message;
      }
    }
    if (error is FormatException && error.message.trim().isNotEmpty) {
      return error.message;
    }
    return 'We could not sign you in. Please check your details and try again.';
  }

  void _clearServerError() {
    if (_serverError != null) setState(() => _serverError = null);
  }

  void _openRegistration() {
    if (_loading) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FamilyRegistrationScreen(
          repository: widget.repository,
          apiClient: widget.apiClient,
        ),
      ),
    );
  }

  void _openForgotPassword() {
    if (_loading) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ForgotPasswordScreen(
          repository: widget.repository,
          apiClient: widget.apiClient,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 820;
            return TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 620),
              curve: Curves.easeOutCubic,
              builder: (context, progress, child) => Opacity(
                opacity: progress,
                child: Transform.translate(
                  offset: Offset(0, 18 * (1 - progress)),
                  child: child,
                ),
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                switchInCurve: Curves.easeOutCubic,
                child: isWide
                    ? _buildWideLayout(constraints)
                    : _buildMobileLayout(constraints),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildWideLayout(BoxConstraints constraints) {
    final panelHeight = constraints.maxHeight > 700
        ? constraints.maxHeight - 52
        : 650.0;
    final formInset = constraints.maxWidth < 1000 ? 34.0 : 58.0;
    return Center(
      key: const ValueKey('wide-login'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 26),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Container(
            height: panelHeight,
            decoration: BoxDecoration(
              color: AppPalette.surface,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: AppPalette.gold.withValues(alpha: .24)),
              boxShadow: [
                BoxShadow(
                  color: AppPalette.darkMaroon.withValues(alpha: .10),
                  blurRadius: 55,
                  offset: const Offset(0, 24),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Expanded(flex: 5, child: _HeritageWelcomePanel()),
                Expanded(
                  flex: 5,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: formInset,
                      vertical: 36,
                    ),
                    child: _buildForm(isWide: true),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileLayout(BoxConstraints constraints) {
    final compact = constraints.maxWidth < 360;
    return SingleChildScrollView(
      key: const ValueKey('mobile-login'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Column(
        children: [
          _MobileWelcomeHeader(compact: compact),
          Transform.translate(
            offset: const Offset(0, -22),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 20),
              child: Container(
                width: double.infinity,
                padding: EdgeInsets.fromLTRB(compact ? 19 : 24, 25, compact ? 19 : 24, 23),
                decoration: BoxDecoration(
                  color: AppPalette.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppPalette.gold.withValues(alpha: .24)),
                  boxShadow: [
                    BoxShadow(
                      color: AppPalette.darkMaroon.withValues(alpha: .08),
                      blurRadius: 30,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: _buildForm(isWide: false),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 28),
            child: _LoginLegalFooter(),
          ),
        ],
      ),
    );
  }

  Widget _buildForm({required bool isWide}) {
    return AutofillGroup(
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isWide) ...[
              const _FormEyebrow(label: 'WELCOME BACK'),
              const SizedBox(height: 13),
              const Text(
                'Sign in to your\nVedicVivah account',
                style: TextStyle(
                  color: AppPalette.ink,
                  fontSize: 34,
                  height: 1.13,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -.6,
                ),
              ),
              const SizedBox(height: 11),
              const Text(
                'Continue your journey towards a meaningful connection.',
                style: TextStyle(
                  color: AppPalette.secondary,
                  fontFamily: 'sans-serif',
                  fontSize: 13,
                  height: 1.55,
                ),
              ),
            ] else ...[
              const Text(
                'Welcome back',
                style: TextStyle(
                  color: AppPalette.ink,
                  fontSize: 28,
                  height: 1.15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'Sign in to continue your journey.',
                style: TextStyle(
                  color: AppPalette.secondary,
                  fontFamily: 'sans-serif',
                  fontSize: 13,
                ),
              ),
            ],
            const SizedBox(height: 29),
            if (_serverError != null) ...[
              _LoginErrorBanner(message: _serverError!),
              const SizedBox(height: 19),
            ],
            _LoginField(
              label: 'EMAIL OR MOBILE NUMBER',
              hint: 'Enter your email or mobile number',
              controller: _identifier,
              icon: Icons.person_outline_rounded,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.username],
              errorText: _identifierError,
              enabled: !_loading,
              onChanged: (_) {
                setState(() => _identifierError = null);
                _clearServerError();
              },
              onSubmitted: (_) => _passwordFocus.requestFocus(),
            ),
            const SizedBox(height: 19),
            _LoginField(
              label: 'PASSWORD',
              hint: 'Enter your password',
              controller: _password,
              focusNode: _passwordFocus,
              icon: Icons.lock_outline_rounded,
              obscureText: !_showPassword,
              keyboardType: TextInputType.visiblePassword,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              errorText: _passwordError,
              enabled: !_loading,
              onChanged: (_) {
                setState(() => _passwordError = null);
                _clearServerError();
              },
              onSubmitted: (_) => _submit(),
              suffix: IconButton(
                tooltip: _showPassword ? 'Hide password' : 'Show password',
                onPressed: _loading
                    ? null
                    : () => setState(() => _showPassword = !_showPassword),
                icon: Icon(
                  _showPassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                  color: AppPalette.secondary,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: _loading
                        ? null
                        : () => setState(() => _rememberMe = !_rememberMe),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 25,
                          height: 25,
                          child: Checkbox(
                            value: _rememberMe,
                            activeColor: AppPalette.maroon,
                            side: const BorderSide(color: AppPalette.gold),
                            onChanged: _loading
                                ? null
                                : (value) => setState(
                                      () => _rememberMe = value ?? false,
                                    ),
                          ),
                        ),
                        const SizedBox(width: 7),
                        const Flexible(
                          child: Text(
                            'Remember me',
                            style: TextStyle(
                              color: AppPalette.secondary,
                              fontFamily: 'sans-serif',
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _loading ? null : _openForgotPassword,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Forgot password?',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 23),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _loading ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppPalette.darkMaroon,
                  foregroundColor: AppPalette.champagne,
                  disabledBackgroundColor: AppPalette.darkMaroon.withValues(alpha: .6),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: _loading
                      ? const SizedBox(
                          key: ValueKey('loading'),
                          height: 21,
                          width: 21,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppPalette.champagne,
                          ),
                        )
                      : const Row(
                          key: ValueKey('idle'),
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'SIGN IN TO YOUR ACCOUNT',
                              style: TextStyle(
                                fontFamily: 'sans-serif',
                                fontSize: 12,
                                letterSpacing: 1.05,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(width: 10),
                            Icon(Icons.arrow_forward_rounded, size: 18),
                          ],
                        ),
                ),
              ),
            ),
            const SizedBox(height: 25),
            Row(
              children: [
                Expanded(child: Container(height: 1, color: AppPalette.border)),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'NEW HERE?',
                    style: TextStyle(
                      color: AppPalette.secondary,
                      fontFamily: 'sans-serif',
                      fontSize: 9,
                      letterSpacing: 1.3,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(child: Container(height: 1, color: AppPalette.border)),
              ],
            ),
            const SizedBox(height: 17),
            SizedBox(
              width: double.infinity,
              height: 49,
              child: OutlinedButton(
                onPressed: _loading ? null : _openRegistration,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppPalette.maroon,
                  side: BorderSide(color: AppPalette.gold.withValues(alpha: .65)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                child: const Text(
                  'CREATE A VEDICVIVAH ACCOUNT',
                  style: TextStyle(
                    fontFamily: 'sans-serif',
                    fontSize: 11,
                    letterSpacing: .7,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            if (isWide) ...[
              const SizedBox(height: 27),
              const _LoginLegalFooter(),
            ],
          ],
        ),
    );
  }
}

class _HeritageWelcomePanel extends StatelessWidget {
  const _HeritageWelcomePanel();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF541126), Color(0xFF741B35), Color(0xFF2E0B1A)],
            ),
          ),
        ),
        const Positioned.fill(child: CustomPaint(painter: _HeritagePatternPainter())),
        Padding(
          padding: const EdgeInsets.fromLTRB(36, 42, 34, 38),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const BrandMark(size: 48, ring: true),
                  const SizedBox(width: 13),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'VEDICVIVAH',
                          style: TextStyle(
                            color: AppPalette.surface,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 2.8,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'A MORE MEANINGFUL BEGINNING',
                          style: TextStyle(
                            color: AppPalette.champagne,
                            fontFamily: 'sans-serif',
                            fontSize: 8,
                            letterSpacing: 1.35,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Container(
                width: 48,
                height: 2,
                color: AppPalette.gold,
              ),
              const SizedBox(height: 25),
              const Text(
                'Where traditions\nmeet forever.',
                style: TextStyle(
                  color: AppPalette.surface,
                  fontSize: 43,
                  height: 1.12,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -.7,
                ),
              ),
              const SizedBox(height: 17),
              const Text(
                'A thoughtful space for families and individuals to discover a life partner with shared values, trust and understanding.',
                style: TextStyle(
                  color: Color(0xFFEAD9BD),
                  fontFamily: 'sans-serif',
                  fontSize: 14,
                  height: 1.75,
                ),
              ),
              const SizedBox(height: 34),
              const _TrustPoint(
                icon: Icons.verified_user_outlined,
                title: 'A trust-led experience',
                subtitle: 'A more considered way to connect.',
              ),
              const SizedBox(height: 19),
              const _TrustPoint(
                icon: Icons.diversity_3_outlined,
                title: 'Made for families',
                subtitle: 'Tradition, respect and shared values.',
              ),
              const Spacer(),
              Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: AppPalette.gold,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 9),
                  const Flexible(
                    child: Text(
                      'A NEW CHAPTER BEGINS WITH A MEANINGFUL CONNECTION',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppPalette.champagne,
                        fontFamily: 'sans-serif',
                        fontSize: 8,
                        letterSpacing: 1.05,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MobileWelcomeHeader extends StatelessWidget {
  const _MobileWelcomeHeader({required this.compact});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: compact ? 218 : 236,
      width: double.infinity,
      child: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF541126), Color(0xFF741B35), Color(0xFF2E0B1A)],
                ),
              ),
            ),
          ),
          const Positioned.fill(
            child: CustomPaint(painter: _HeritagePatternPainter()),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(compact ? 21 : 25, 24, 25, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const BrandMark(size: 39, ring: true),
                    const SizedBox(width: 11),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'VEDICVIVAH',
                          style: TextStyle(
                            color: AppPalette.surface,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 2.2,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'A MORE MEANINGFUL BEGINNING',
                          style: TextStyle(
                            color: AppPalette.champagne,
                            fontFamily: 'sans-serif',
                            fontSize: 7,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  'Where traditions meet forever.',
                  style: TextStyle(
                    color: AppPalette.surface,
                    fontSize: compact ? 27 : 30,
                    height: 1.12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  'Your journey towards a meaningful connection starts here.',
                  style: TextStyle(
                    color: AppPalette.champagne,
                    fontFamily: 'sans-serif',
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TrustPoint extends StatelessWidget {
  const _TrustPoint({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          height: 39,
          width: 39,
          decoration: BoxDecoration(
            color: AppPalette.surface.withValues(alpha: .09),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppPalette.champagne.withValues(alpha: .22)),
          ),
          child: Icon(icon, color: AppPalette.champagne, size: 19),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppPalette.surface,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppPalette.champagne,
                  fontFamily: 'sans-serif',
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FormEyebrow extends StatelessWidget {
  const _FormEyebrow({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 25, height: 1, color: AppPalette.gold),
        const SizedBox(width: 9),
        Text(
          label,
          style: const TextStyle(
            color: AppPalette.gold,
            fontFamily: 'sans-serif',
            fontSize: 10,
            letterSpacing: 1.8,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _LoginField extends StatelessWidget {
  const _LoginField({
    required this.label,
    required this.hint,
    required this.controller,
    required this.icon,
    this.focusNode,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.errorText,
    this.enabled = true,
    this.obscureText = false,
    this.suffix,
    this.onChanged,
    this.onSubmitted,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final IconData icon;
  final FocusNode? focusNode;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final String? errorText;
  final bool enabled;
  final bool obscureText;
  final Widget? suffix;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppPalette.ink,
            fontFamily: 'sans-serif',
            fontSize: 10,
            letterSpacing: .9,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 9),
        TextField(
          controller: controller,
          focusNode: focusNode,
          enabled: enabled,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          autofillHints: autofillHints,
          obscureText: obscureText,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          style: const TextStyle(
            color: AppPalette.ink,
            fontFamily: 'sans-serif',
            fontSize: 14,
          ),
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, size: 19, color: AppPalette.gold),
            suffixIcon: suffix,
            errorText: errorText,
            filled: true,
            fillColor: const Color(0xFFFFFEFC),
            contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 17),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(color: AppPalette.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(color: AppPalette.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(color: AppPalette.gold, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(color: AppPalette.error),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(color: AppPalette.error, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

class _LoginErrorBanner extends StatelessWidget {
  const _LoginErrorBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppPalette.error.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppPalette.error.withValues(alpha: .22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded, color: AppPalette.error, size: 19),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppPalette.error,
                fontFamily: 'sans-serif',
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginLegalFooter extends StatelessWidget {
  const _LoginLegalFooter();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.lock_outline_rounded, color: AppPalette.gold, size: 13),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            'YOUR ACCOUNT DETAILS ARE HANDLED WITH CARE',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppPalette.secondary.withValues(alpha: .9),
              fontFamily: 'sans-serif',
              fontSize: 8,
              letterSpacing: .85,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _HeritagePatternPainter extends CustomPainter {
  const _HeritagePatternPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = AppPalette.champagne.withValues(alpha: .075)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final dot = Paint()
      ..color = AppPalette.gold.withValues(alpha: .42)
      ..style = PaintingStyle.fill;

    final center = Offset(size.width * .92, size.height * .16);
    for (var i = 0; i < 7; i++) {
      canvas.drawCircle(center, 35.0 + i * 22, line);
    }
    for (var ring = 0; ring < 4; ring++) {
      final radius = 42.0 + ring * 18;
      for (var point = 0; point < 12; point++) {
        final angle = point * 3.141592653589793 / 6;
        final offset = Offset(
          center.dx + radius * math.cos(angle),
          center.dy + radius * math.sin(angle),
        );
        canvas.drawCircle(offset, 1.5, dot);
      }
    }

    final bottomCenter = Offset(size.width * .08, size.height * .91);
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(bottomCenter, 28.0 + i * 21, line);
    }
  }

  @override
  bool shouldRepaint(covariant _HeritagePatternPainter oldDelegate) => false;
}

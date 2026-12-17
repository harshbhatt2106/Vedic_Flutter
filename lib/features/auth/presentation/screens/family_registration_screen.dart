import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/utils/device_sim_check.dart';
import '../../data/repositories/auth_repository.dart';
import '../../domain/auth_validation.dart';
import '../widgets/auth_feedback.dart';
import '../widgets/auth_heritage_layout.dart';
import '../widgets/auth_text_field.dart';
import 'login_screen.dart';
import 'registration_screen.dart';

// Mirrors Web's FamilyRegistrationPage.tsx: the single registration entry
// point. Picking "Myself" routes straight to the existing individual
// RegistrationScreen; the other relations collect the registrant's own
// details plus the profile-owner's details, then verify an OTP sent via SMS
// to the REGISTRANT's mobile number (POST /auth/register-family), reusing
// the same /auth/verify-email and /auth/resend-email-otp endpoints as
// individual registration.
enum _FamilyStep { relation, details, ownerDetails, otp, success }

const _registrantRelations = ['Father', 'Mother', 'Guardian', 'Brother', 'Sister', 'Other'];
const _candidateRelations = ['Son', 'Daughter', 'Brother', 'Sister'];

class FamilyRegistrationScreen extends StatefulWidget {
  const FamilyRegistrationScreen({super.key, required this.repository, required this.apiClient});
  final AuthRepository repository;
  final ApiClient apiClient;
  @override
  State<FamilyRegistrationScreen> createState() => _FamilyRegistrationScreenState();
}

class _FamilyRegistrationScreenState extends State<FamilyRegistrationScreen> {
  _FamilyStep _step = _FamilyStep.relation;
  String? _candidateRelation;

  String? _registrantRelation;
  final _registrantFirst = TextEditingController(), _registrantLast = TextEditingController(), _registrantEmail = TextEditingController(), _registrantMobile = TextEditingController();
  final _ownerFirst = TextEditingController(), _ownerLast = TextEditingController(), _ownerEmail = TextEditingController(), _ownerMobile = TextEditingController();
  final _password = TextEditingController(), _otp = TextEditingController();

  String? _profileOwnerVerificationId, _error, _info;
  bool _loading = false, _resending = false, _showPassword = false, _verified = false;
  int _cooldown = 0, _resendCount = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in [_registrantFirst, _registrantLast, _registrantEmail, _registrantMobile, _ownerFirst, _ownerLast, _ownerEmail, _ownerMobile, _password, _otp]) {
      c.dispose();
    }
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_cooldown <= 1) { timer.cancel(); setState(() => _cooldown = 0); }
      else { setState(() => _cooldown--); }
    });
  }

  String _describeError(Object error, String fallback) {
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
    return fallback;
  }

  void _continueFromDetails() {
    FocusScope.of(context).unfocus();
    final errors = <String>[];
    if (_registrantFirst.text.trim().isEmpty) errors.add('Your first name is required.');
    if (_registrantRelation == null) errors.add('Please select your relation to the candidate.');
    final registrantEmailErr = AuthValidation.email(_registrantEmail.text);
    if (registrantEmailErr != null) errors.add('Your email: $registrantEmailErr');
    final registrantMobileErr = AuthValidation.mobile(_registrantMobile.text);
    if (registrantMobileErr != null) errors.add('Your mobile: $registrantMobileErr');
    if (errors.isNotEmpty) { setState(() => _error = errors.join('\n')); return; }
    setState(() { _error = null; _step = _FamilyStep.ownerDetails; });
  }

  Future<void> _submitDetails() async {
    FocusScope.of(context).unfocus();
    if (_loading) return;
    final errors = <String>[];
    if (_ownerFirst.text.trim().isEmpty) errors.add("The candidate's first name is required.");
    final ownerEmailErr = AuthValidation.email(_ownerEmail.text);
    if (ownerEmailErr != null) errors.add("Candidate's email: $ownerEmailErr");
    final ownerMobileErr = AuthValidation.mobile(_ownerMobile.text);
    if (ownerMobileErr != null) errors.add("Candidate's mobile: $ownerMobileErr");
    final passwordErr = AuthValidation.password(_password.text);
    if (passwordErr != null) errors.add(passwordErr);
    if (errors.isNotEmpty) { setState(() => _error = errors.join('\n')); return; }

    if (_registrantMobile.text == _ownerMobile.text) {
      setState(() => _error = 'You and the profile owner must each have your own mobile number.');
      return;
    }
    if (_registrantEmail.text.trim().toLowerCase() == _ownerEmail.text.trim().toLowerCase()) {
      setState(() => _error = 'You and the profile owner must each have your own email address.');
      return;
    }

    setState(() { _loading = true; _error = null; _info = null; });
    final simMatch = await DeviceSimCheck.matches(_registrantMobile.text);
    if (!mounted) return;
    if (simMatch == SimMatchResult.mismatch) {
      setState(() {
        _loading = false;
        _error = 'Your mobile number is not active on this phone. Please register with the mobile number that is actually in this device.';
      });
      return;
    }
    try {
      final result = await widget.repository.registerFamily(
        relationType: _candidateRelation!,
        registrant: {
          'firstName': _registrantFirst.text.trim(),
          if (_registrantLast.text.trim().isNotEmpty) 'lastName': _registrantLast.text.trim(),
          'email': _registrantEmail.text.trim(),
          'mobile': _registrantMobile.text,
          'registrantRelation': _registrantRelation,
        },
        profileOwner: {
          'firstName': _ownerFirst.text.trim(),
          if (_ownerLast.text.trim().isNotEmpty) 'lastName': _ownerLast.text.trim(),
          'email': _ownerEmail.text.trim(),
          'mobile': _ownerMobile.text,
        },
        password: _password.text,
      );
      if (!mounted) return;
      setState(() {
        _profileOwnerVerificationId = result.profileOwnerVerificationId;
        _otp.clear(); _resendCount = 0;
        _info = result.message;
        _step = _FamilyStep.otp;
      });
      _startCooldown();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _describeError(error, 'Registration failed. Please try again.'));
    } finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _verify() async {
    if (_loading || _verified || _profileOwnerVerificationId == null) return;
    final validation = AuthValidation.otp(_otp.text);
    if (validation != null) { setState(() => _error = validation); return; }
    FocusScope.of(context).unfocus();
    setState(() { _loading = true; _error = null; _info = null; });
    try {
      await widget.repository.verifyEmail(registrationId: _profileOwnerVerificationId!, otp: _otp.text);
      if (!mounted) return;
      setState(() { _verified = true; _step = _FamilyStep.success; _info = 'Your mobile number has been verified. The family profile is now active.'; });
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => LoginScreen(repository: widget.repository, apiClient: widget.apiClient)), (_) => false);
    } catch (error) {
      if (!mounted) return;
      final description = error is ApiException && error.kind == ApiFailureKind.timeout
          ? null
          : _describeError(error, 'OTP verification failed. Please try again.');
      if (description != null) setState(() => _error = description);
    } finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _resend() async {
    if (_profileOwnerVerificationId == null || _resending || _loading || _verified || _cooldown > 0 || _resendCount >= 3) return;
    setState(() { _resending = true; _error = null; _info = null; });
    try {
      final message = await widget.repository.resendEmailOtp(_profileOwnerVerificationId!);
      if (!mounted) return;
      setState(() { _otp.clear(); _resendCount++; _info = message; });
      _startCooldown();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error is ApiException && error.kind == ApiFailureKind.server
          ? error.message
          : 'Unable to resend OTP. Please try again.');
    } finally { if (mounted) setState(() => _resending = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppPalette.background,
    body: SafeArea(
      child: AuthHeritageLayout(
        onBack: _loading ? null : () {
          if (_step == _FamilyStep.details) {
            setState(() { _step = _FamilyStep.relation; _error = null; _info = null; });
            return;
          }
          if (_step == _FamilyStep.ownerDetails) {
            setState(() { _step = _FamilyStep.details; _error = null; _info = null; });
            return;
          }
          Navigator.of(context).maybePop();
        },
        eyebrow: 'Family registration',
        title: switch (_step) {
          _FamilyStep.relation => 'Who are you\nregistering for?',
          _FamilyStep.details => 'Tell us about\nyou.',
          _FamilyStep.ownerDetails => 'Tell us about\nthe candidate.',
          _FamilyStep.otp => 'Verify your\nmobile number.',
          _FamilyStep.success => 'Family\nregistered.',
        },
        subtitle: switch (_step) {
          _FamilyStep.relation => 'Registering for yourself, or on behalf of your family? This decides whose details we collect.',
          _FamilyStep.details => "We just need a little about you, as the person creating this account.",
          _FamilyStep.ownerDetails => 'Now the full details of the person seeking a match.',
          _FamilyStep.otp => "We've sent a 6-digit verification code via SMS to your own mobile number, as the person creating this account.",
          _FamilyStep.success => 'Your mobile number has been verified. Redirecting to login...',
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_error != null) ...[
              AuthFeedback(message: _error!),
              const SizedBox(height: 16),
            ],
            if (_info != null) ...[
              AuthFeedback(message: _info!, isSuccess: _verified),
              const SizedBox(height: 16),
            ],
            if (_step == _FamilyStep.relation) _relationForm(),
            if (_step == _FamilyStep.details) _detailsForm(),
            if (_step == _FamilyStep.ownerDetails) _ownerDetailsForm(),
            if (_step == _FamilyStep.otp) _otpForm(),
            if (_step == _FamilyStep.success)
              const Center(child: Icon(Icons.check_circle_outline, color: Color(0xFF356B4A), size: 42)),
          ],
        ),
      ),
    ),
  );

  Widget _relationForm() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const Text('RELATION', style: TextStyle(fontFamily: 'sans-serif', fontSize: 12, fontWeight: FontWeight.w600, color: AppPalette.secondary)),
    const SizedBox(height: 8),
    _RelationTile(label: 'Myself', selected: _candidateRelation == 'Myself', onTap: () => setState(() => _candidateRelation = 'Myself')),
    const SizedBox(height: 8),
    ..._candidateRelations.map((r) => Padding(padding: const EdgeInsets.only(bottom: 8), child: _RelationTile(label: r, selected: _candidateRelation == r, onTap: () => setState(() => _candidateRelation = r)))),
    const SizedBox(height: 18),
    SizedBox(width: double.infinity, child: ElevatedButton(
      onPressed: _candidateRelation == null ? null : () {
        if (_candidateRelation == 'Myself') {
          Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => RegistrationScreen(repository: widget.repository, apiClient: widget.apiClient)));
          return;
        }
        setState(() => _step = _FamilyStep.details);
      },
      child: const Text('CONTINUE'),
    )),
    const SizedBox(height: 18),
    _loginLink(),
  ]);

  Widget _detailsForm() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text('Your details (you — registering on their behalf)', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 13, fontWeight: FontWeight.w700, color: AppPalette.darkMaroon)),
    const SizedBox(height: 12),
    const Text('YOUR RELATION TO THEM', style: TextStyle(fontFamily: 'sans-serif', fontSize: 12, fontWeight: FontWeight.w600, color: AppPalette.secondary)),
    const SizedBox(height: 8),
    DropdownButtonFormField<String>(
      initialValue: _registrantRelation,
      hint: const Text('Select your relation'),
      items: _registrantRelations.map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
      onChanged: (v) => setState(() => _registrantRelation = v),
    ),
    const SizedBox(height: 15),
    AuthTextField(controller: _registrantFirst, label: 'YOUR FIRST NAME', hint: 'First name', prefixIcon: Icons.person_outline_rounded),
    const SizedBox(height: 15),
    AuthTextField(controller: _registrantLast, label: 'YOUR LAST NAME (OPTIONAL)', hint: 'Last name'),
    const SizedBox(height: 15),
    AuthTextField(controller: _registrantEmail, label: 'YOUR EMAIL ADDRESS', hint: 'Enter your email address', prefixIcon: Icons.mail_outline_rounded, keyboardType: TextInputType.emailAddress),
    const SizedBox(height: 15),
    AuthTextField(controller: _registrantMobile, label: 'YOUR MOBILE NUMBER', hint: '10-digit mobile number', prefixIcon: Icons.phone_outlined, keyboardType: TextInputType.phone, maxLength: 10, onChanged: (value) {
      final digits = value.replaceAll(RegExp(r'\D'), '');
      if (digits != value) _registrantMobile.value = TextEditingValue(text: digits.length > 10 ? digits.substring(0, 10) : digits, selection: TextSelection.collapsed(offset: digits.length.clamp(0, 10).toInt()));
    }),
    const SizedBox(height: 4),
    const Text("We'll send a verification code via SMS to this number to confirm it's really you.", style: TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary)),
    const SizedBox(height: 22),
    SizedBox(width: double.infinity, child: ElevatedButton(onPressed: _continueFromDetails, child: const Text('CONTINUE'))),
  ]);

  Widget _ownerDetailsForm() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text('Person whose matrimonial profile is being created', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 13, fontWeight: FontWeight.w700, color: AppPalette.darkMaroon)),
    const SizedBox(height: 12),
    AuthTextField(controller: _ownerFirst, label: 'FIRST NAME', hint: 'First name', prefixIcon: Icons.person_outline_rounded),
    const SizedBox(height: 15),
    AuthTextField(controller: _ownerLast, label: 'LAST NAME (OPTIONAL)', hint: 'Last name'),
    const SizedBox(height: 15),
    AuthTextField(controller: _ownerEmail, label: 'EMAIL ADDRESS', hint: 'Email address', prefixIcon: Icons.mail_outline_rounded, keyboardType: TextInputType.emailAddress),
    const SizedBox(height: 15),
    AuthTextField(controller: _ownerMobile, label: 'MOBILE NUMBER', hint: '10-digit mobile number', prefixIcon: Icons.phone_outlined, keyboardType: TextInputType.phone, maxLength: 10, onChanged: (value) {
      final digits = value.replaceAll(RegExp(r'\D'), '');
      if (digits != value) _ownerMobile.value = TextEditingValue(text: digits.length > 10 ? digits.substring(0, 10) : digits, selection: TextSelection.collapsed(offset: digits.length.clamp(0, 10).toInt()));
    }),
    const SizedBox(height: 22),
    AuthTextField(controller: _password, label: 'SET A PASSWORD FOR THEIR ACCOUNT', hint: 'Minimum 8 characters', prefixIcon: Icons.lock_outline_rounded, obscureText: !_showPassword, suffix: IconButton(onPressed: () => setState(() => _showPassword = !_showPassword), icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: AppPalette.secondary))),
    const SizedBox(height: 4),
    const Text("This password signs in to the account (using the candidate's email/mobile as the login ID). You verify it with the OTP sent to your own mobile number next.", style: TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary)),
    const SizedBox(height: 22),
    SizedBox(width: double.infinity, child: ElevatedButton(onPressed: _loading ? null : _submitDetails, child: _loading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppPalette.champagne)) : const Text('REGISTER FAMILY'))),
  ]);

  Widget _otpForm() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    TextField(
      controller: _otp, enabled: !_loading && !_verified, keyboardType: TextInputType.number, textInputAction: TextInputAction.done,
      autofillHints: const [AutofillHints.oneTimeCode], inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
      textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 25, letterSpacing: 12, fontWeight: FontWeight.w700, color: AppPalette.darkMaroon),
      decoration: const InputDecoration(labelText: '6-DIGIT SMS OTP', hintText: '••••••'),
      onChanged: (_) { if (_error != null) setState(() => _error = null); },
    ),
    const SizedBox(height: 18),
    SizedBox(width: double.infinity, child: ElevatedButton(onPressed: _loading || _verified ? null : _verify, child: _loading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppPalette.champagne)) : Text(_verified ? 'VERIFIED' : 'VERIFY MOBILE NUMBER'))),
    const SizedBox(height: 10),
    Center(child: TextButton(onPressed: _resending || _loading || _verified || _cooldown > 0 || _resendCount >= 3 ? null : _resend, child: Text(_resendCount >= 3 ? 'Maximum 3 resends reached' : _cooldown > 0 ? 'Resend code in ${_cooldown}s' : _resending ? 'Requesting new code…' : 'Resend OTP'))),
    const SizedBox(height: 6),
    const Center(child: Text("Make sure your mobile number has signal and try again if it doesn't arrive.", style: TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary), textAlign: TextAlign.center)),
  ]);

  Widget _loginLink() => Wrap(alignment: WrapAlignment.center, children: [
    const Text('Already a member? ', style: TextStyle(fontFamily: 'sans-serif', color: AppPalette.secondary, fontSize: 13)),
    GestureDetector(onTap: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => LoginScreen(repository: widget.repository, apiClient: widget.apiClient))), child: const Text('Sign in', style: TextStyle(fontFamily: 'sans-serif', color: AppPalette.maroon, fontWeight: FontWeight.w700, fontSize: 13))),
  ]);
}

class _RelationTile extends StatelessWidget {
  const _RelationTile({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(color: Colors.transparent, child: InkWell(
    onTap: onTap, borderRadius: BorderRadius.circular(13),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        color: selected ? AppPalette.champagne.withValues(alpha: .4) : AppPalette.background,
        border: Border.all(color: selected ? AppPalette.maroon : AppPalette.border),
      ),
      child: Row(children: [
        Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded, size: 19, color: selected ? AppPalette.maroon : AppPalette.secondary),
        const SizedBox(width: 10),
        Text(label, style: TextStyle(fontFamily: 'sans-serif', fontSize: 14, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: selected ? AppPalette.darkMaroon : AppPalette.ink)),
      ]),
    ),
  ));
}

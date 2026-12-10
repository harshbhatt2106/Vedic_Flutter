import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/brand_mark.dart';
import '../../../../core/api/api_client.dart';
import '../../data/models/auth_models.dart';
import '../../data/repositories/auth_repository.dart';
import 'auth_role_landing_screen.dart';
import 'landing_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    required this.repository,
    required this.apiClient,
  });

  final AuthRepository repository;
  final ApiClient apiClient;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final Future<AuthSession?> _session = widget.repository.restoreSession();

  @override
  Widget build(BuildContext context) => FutureBuilder<AuthSession?>(
    future: _session,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const _StartupExperience();
      }

      final session = snapshot.data;
      return session == null
          ? LandingScreen(
              repository: widget.repository,
              apiClient: widget.apiClient,
            )
          : AuthRoleLandingScreen(
              repository: widget.repository,
              apiClient: widget.apiClient,
              session: session,
            );
    },
  );
}

class _StartupExperience extends StatelessWidget {
  const _StartupExperience();

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: const SystemUiOverlayStyle(
      statusBarColor: AppPalette.background,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: AppPalette.background,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
    child: Scaffold(
      backgroundColor: AppPalette.background,
      body: Stack(
        children: [
          const Positioned(
            top: -94,
            right: -86,
            child: _Ornament(diameter: 250, opacity: .20),
          ),
          const Positioned(
            bottom: -118,
            left: -104,
            child: _Ornament(diameter: 290, opacity: .15),
          ),
          SafeArea(
            child: Center(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: .88, end: 1),
                duration: const Duration(milliseconds: 760),
                curve: Curves.easeOutCubic,
                builder: (context, scale, child) => Opacity(
                  opacity: ((scale - .88) / .12).clamp(0.0, 1.0).toDouble(),
                  child: Transform.scale(scale: scale, child: child),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppPalette.gold.withValues(alpha: .52),
                        ),
                      ),
                      child: const BrandMark(size: 94, ring: true),
                    ),
                    const SizedBox(height: 27),
                    const Text(
                      'VEDICVIVAH',
                      style: TextStyle(
                        color: AppPalette.darkMaroon,
                        fontFamily: 'serif',
                        fontSize: 23,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 4.2,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(width: 25, height: 1, color: AppPalette.gold),
                        const SizedBox(width: 10),
                        const Text(
                          'A MORE MEANINGFUL BEGINNING',
                          style: TextStyle(
                            color: AppPalette.secondary,
                            fontFamily: 'sans-serif',
                            fontSize: 8,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.55,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(width: 25, height: 1, color: AppPalette.gold),
                      ],
                    ),
                    const SizedBox(height: 34),
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.6,
                        color: AppPalette.gold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Ornament extends StatelessWidget {
  const _Ornament({required this.diameter, required this.opacity});
  final double diameter;
  final double opacity;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: SizedBox(
      width: diameter,
      height: diameter,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: AppPalette.gold.withValues(alpha: opacity),
            width: 1,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AppPalette.gold.withValues(alpha: opacity * .7),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

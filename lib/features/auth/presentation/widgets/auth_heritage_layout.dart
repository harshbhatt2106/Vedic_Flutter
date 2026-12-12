import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/brand_mark.dart';

/// Shared responsive auth presentation used by registration flows.
/// This widget owns presentation only; callers retain all form and auth logic.
class AuthHeritageLayout extends StatelessWidget {
  const AuthHeritageLayout({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.child,
    this.onBack,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final Widget child;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 820;
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 620),
          curve: Curves.easeOutCubic,
          builder: (context, value, content) => Opacity(
            opacity: value,
            child: Transform.translate(
              offset: Offset(0, 16 * (1 - value)),
              child: content,
            ),
          ),
          child: wide ? _wide(constraints) : _mobile(constraints),
        );
      },
    );
  }

  Widget _wide(BoxConstraints constraints) {
    final panelHeight = math.max(680.0, constraints.maxHeight - 36).toDouble();
    return Center(
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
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
                  Expanded(flex: 42, child: _HeritageBrandPanel(onBack: onBack)),
                  Expanded(
                    flex: 58,
                    child: SingleChildScrollView(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(48, 42, 48, 38),
                      child: _formContent(),
                    ),
                  ),
                ],
              ),
          ),
        ),
      ),
    );
  }

  Widget _mobile(BoxConstraints constraints) {
    final compact = constraints.maxWidth < 360;
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Column(
        children: [
          _MobileBrandHeader(compact: compact, onBack: onBack),
          Transform.translate(
            offset: const Offset(0, -22),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 20),
              child: Container(
                width: double.infinity,
                padding: EdgeInsets.fromLTRB(
                  compact ? 18 : 23, 24, compact ? 18 : 23, 25,
                ),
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
                child: _formContent(),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 28),
            child: _AuthTrustFooter(),
          ),
        ],
      ),
    );
  }

  Widget _formContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(width: 25, height: 1, color: AppPalette.gold),
            const SizedBox(width: 9),
            Text(
              eyebrow.toUpperCase(),
              style: const TextStyle(
                color: AppPalette.gold,
                fontFamily: 'sans-serif',
                fontSize: 10,
                letterSpacing: 1.8,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 13),
        Text(
          title,
          style: const TextStyle(
            color: AppPalette.ink,
            fontSize: 32,
            height: 1.13,
            fontWeight: FontWeight.w600,
            letterSpacing: -.5,
          ),
        ),
        const SizedBox(height: 11),
        Text(
          subtitle,
          style: const TextStyle(
            color: AppPalette.secondary,
            fontFamily: 'sans-serif',
            fontSize: 13,
            height: 1.55,
          ),
        ),
        const SizedBox(height: 27),
        child,
      ],
    );
  }
}

class _HeritageBrandPanel extends StatelessWidget {
  const _HeritageBrandPanel({this.onBack});
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => Stack(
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
            Row(children: [
              if (onBack != null) ...[
                IconButton(
                  onPressed: onBack,
                  tooltip: 'Go back',
                  icon: const Icon(Icons.arrow_back_rounded, color: AppPalette.champagne),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(width: 38, height: 38),
                ),
                const SizedBox(width: 8),
              ],
              const BrandMark(size: 48, ring: true),
              const SizedBox(width: 13),
              const Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('VEDICVIVAH', style: TextStyle(
                    color: AppPalette.surface, fontSize: 18,
                    fontWeight: FontWeight.w700, letterSpacing: 2.8,
                  )),
                  SizedBox(height: 4),
                  Text('A MORE MEANINGFUL BEGINNING', style: TextStyle(
                    color: AppPalette.champagne, fontFamily: 'sans-serif',
                    fontSize: 8, letterSpacing: 1.35, fontWeight: FontWeight.w600,
                  )),
                ],
              )),
            ]),
            const Spacer(),
            Container(width: 48, height: 2, color: AppPalette.gold),
            const SizedBox(height: 25),
            const Text('Where traditions\nmeet forever.', style: TextStyle(
              color: AppPalette.surface, fontSize: 43, height: 1.12,
              fontWeight: FontWeight.w500, letterSpacing: -.7,
            )),
            const SizedBox(height: 17),
            const Text(
              'A thoughtful space for families and individuals to discover a life partner with shared values, trust and understanding.',
              style: TextStyle(
                color: Color(0xFFEAD9BD), fontFamily: 'sans-serif',
                fontSize: 14, height: 1.75,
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
            const _AuthTrustFooter(),
          ],
        ),
      ),
    ],
  );
}

class _MobileBrandHeader extends StatelessWidget {
  const _MobileBrandHeader({required this.compact, this.onBack});
  final bool compact;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: compact ? 218 : 236,
    width: double.infinity,
    child: Stack(children: [
      const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xFF541126), Color(0xFF741B35), Color(0xFF2E0B1A)],
        ),
      ))),
      const Positioned.fill(child: CustomPaint(painter: _HeritagePatternPainter())),
      Padding(
        padding: EdgeInsets.fromLTRB(compact ? 21 : 25, 24, 25, 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (onBack != null) ...[
              IconButton(
                onPressed: onBack,
                tooltip: 'Go back',
                icon: const Icon(Icons.arrow_back_rounded, color: AppPalette.champagne),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(width: 34, height: 34),
              ),
              const SizedBox(width: 5),
            ],
            const BrandMark(size: 39, ring: true),
            const SizedBox(width: 11),
            const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('VEDICVIVAH', style: TextStyle(
                color: AppPalette.surface, fontSize: 16,
                fontWeight: FontWeight.w700, letterSpacing: 2.2,
              )),
              SizedBox(height: 3),
              Text('A MORE MEANINGFUL BEGINNING', style: TextStyle(
                color: AppPalette.champagne, fontFamily: 'sans-serif',
                fontSize: 7, letterSpacing: 1.1,
              )),
            ]),
          ]),
          const Spacer(),
          Text('Where traditions meet forever.', style: TextStyle(
            color: AppPalette.surface, fontSize: compact ? 27 : 30,
            height: 1.12, fontWeight: FontWeight.w500,
          )),
          const SizedBox(height: 7),
          const Text('Your journey towards a meaningful connection starts here.',
            style: TextStyle(
              color: AppPalette.champagne, fontFamily: 'sans-serif',
              fontSize: 12, height: 1.4,
            ),
          ),
        ]),
      ),
    ]),
  );
}

class _TrustPoint extends StatelessWidget {
  const _TrustPoint({required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Row(children: [
    Container(
      height: 39, width: 39,
      decoration: BoxDecoration(
        color: AppPalette.surface.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppPalette.champagne.withValues(alpha: .22)),
      ),
      child: Icon(icon, color: AppPalette.champagne, size: 19),
    ),
    const SizedBox(width: 13),
    Expanded(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(
          color: AppPalette.surface, fontSize: 14, fontWeight: FontWeight.w600,
        )),
        const SizedBox(height: 3),
        Text(subtitle, style: const TextStyle(
          color: AppPalette.champagne, fontFamily: 'sans-serif', fontSize: 11,
        )),
      ],
    )),
  ]);
}

class _AuthTrustFooter extends StatelessWidget {
  const _AuthTrustFooter();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      const Icon(Icons.lock_outline_rounded, color: AppPalette.gold, size: 13),
      const SizedBox(width: 7),
      Flexible(child: Text(
        'YOUR ACCOUNT DETAILS ARE HANDLED WITH CARE',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: AppPalette.secondary.withValues(alpha: .9),
          fontFamily: 'sans-serif', fontSize: 8,
          letterSpacing: .85, fontWeight: FontWeight.w600,
        ),
      )),
    ],
  );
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
        final angle = point * math.pi / 6;
        canvas.drawCircle(
          Offset(center.dx + radius * math.cos(angle), center.dy + radius * math.sin(angle)),
          1.5,
          dot,
        );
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

import 'package:flutter/material.dart';
import 'app_theme.dart';

/// The one true VedicVivah logo (assets/images/vedicvivah_logo.png — the same
/// file used on the web app and in the MAUI app's Resources/Images). Use this
/// everywhere a brand mark is needed instead of a placeholder icon.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 40, this.ring = true, this.glow = false});
  final double size;
  final bool ring;
  /// Wraps the mark in a soft gold/champagne gradient halo, for placements
  /// on a dark background (e.g. the admin drawer header) where a plain white
  /// disc reads flat. Leave off on light surfaces (login, app bars).
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final mark = Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * .14),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppPalette.surface,
        border: ring ? Border.all(color: AppPalette.gold, width: 1.2) : null,
        boxShadow: [BoxShadow(color: AppPalette.darkMaroon.withValues(alpha: .12), blurRadius: 10, offset: const Offset(0, 3))],
      ),
      child: ClipOval(
        child: Image.asset('assets/images/vedicvivah_logo.png', fit: BoxFit.contain),
      ),
    );
    if (!glow) return mark;
    final haloSize = size * 1.55;
    return Container(
      width: haloSize,
      height: haloSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [
          AppPalette.gold.withValues(alpha: .55),
          AppPalette.champagne.withValues(alpha: .18),
          Colors.transparent,
        ]),
      ),
      child: mark,
    );
  }
}

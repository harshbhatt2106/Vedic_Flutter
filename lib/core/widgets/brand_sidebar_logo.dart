import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';

/// Full-colour official VedicVivah logo plaque for navigation drawers.
/// Keeps the source image's aspect ratio and renders it without clipping.
class BrandSidebarLogo extends StatelessWidget {
  const BrandSidebarLogo({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 148,
      height: 98,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppPalette.champagne, width: 1),
        boxShadow: [
          BoxShadow(
            color: AppPalette.darkMaroon.withValues(alpha: .16),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Image.asset(
        'assets/images/vedicvivah_logo.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        excludeFromSemantics: false,
        semanticLabel: 'VedicVivah official logo',
      ),
    );
  }
}

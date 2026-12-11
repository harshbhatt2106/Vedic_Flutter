import 'package:flutter/material.dart';

/// White monochrome VedicVivah mark for the royal-maroon sidebar header.
/// The source PNG has an alpha channel, so its transparent silhouette is
/// preserved while all visible logo artwork is rendered white.
class BrandSidebarLogo extends StatelessWidget {
  const BrandSidebarLogo({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 148,
      height: 98,
      child: ColorFiltered(
        colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
        child: Image.asset(
          'assets/images/vedicvivah_logo.png',
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          excludeFromSemantics: false,
          semanticLabel: 'VedicVivah official logo',
        ),
      ),
    );
  }
}

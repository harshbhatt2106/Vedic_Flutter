import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/brand_mark.dart';

class AuthBrandHeader extends StatelessWidget {
  const AuthBrandHeader({super.key, required this.eyebrow, required this.title, required this.subtitle});
  final String eyebrow, title, subtitle;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Row(children: [
      const BrandMark(size: 32),
      const SizedBox(width: 10),
      const Text('VEDICVIVAH', style: TextStyle(color: AppPalette.darkMaroon, fontFamily: 'serif', fontWeight: FontWeight.w700, letterSpacing: 2.2, fontSize: 14)),
    ]),
    const SizedBox(height: 20),
    Row(children: [Container(width: 24, height: 1, color: AppPalette.gold), const SizedBox(width: 9), Text(eyebrow.toUpperCase(), style: const TextStyle(fontFamily: 'sans-serif', fontSize: 9, letterSpacing: 1.8, fontWeight: FontWeight.w700, color: AppPalette.gold))]),
    const SizedBox(height: 10),
    Text(title, style: const TextStyle(fontSize: 26, height: 1.18, fontWeight: FontWeight.w600, color: AppPalette.ink)),
    const SizedBox(height: 7),
    Text(subtitle, style: const TextStyle(fontFamily: 'sans-serif', color: AppPalette.secondary, fontSize: 13, height: 1.5)),
  ]);
}

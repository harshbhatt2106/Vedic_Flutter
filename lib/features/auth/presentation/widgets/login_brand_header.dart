import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/brand_mark.dart';

class LoginBrandHeader extends StatelessWidget {
  const LoginBrandHeader({super.key, required this.eyebrow, required this.title, required this.subtitle});
  final String eyebrow, title, subtitle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            const BrandMark(size: 48, ring: true),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'VEDICVIVAH',
                    style: TextStyle(
                      color: AppPalette.darkMaroon,
                      fontFamily: 'serif',
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2.5,
                      fontSize: 17,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'A MORE MEANINGFUL BEGINNING',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'sans-serif',
                      fontSize: 8,
                      letterSpacing: 1.25,
                      fontWeight: FontWeight.w700,
                      color: AppPalette.secondary.withValues(alpha: .9),
                    ),
                  ),
                ],
              ),
            ),
            if (constraints.maxWidth >= 270) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: AppPalette.champagne.withValues(alpha: .45),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: AppPalette.gold.withValues(alpha: .25)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.verified_user_outlined, size: 12, color: AppPalette.maroon),
                    SizedBox(width: 5),
                    Text('TRUSTED', style: TextStyle(fontFamily: 'sans-serif', fontSize: 8, letterSpacing: .8, fontWeight: FontWeight.w700, color: AppPalette.darkMaroon)),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 26),
      Row(
        children: [
          Container(width: 26, height: 1, color: AppPalette.gold),
          const SizedBox(width: 10),
          Text(
            eyebrow.toUpperCase(),
            style: const TextStyle(fontFamily: 'sans-serif', fontSize: 9, letterSpacing: 1.8, fontWeight: FontWeight.w700, color: AppPalette.gold),
          ),
        ],
      ),
      const SizedBox(height: 11),
      Text(
        title,
        style: const TextStyle(fontSize: 31, height: 1.12, fontWeight: FontWeight.w600, color: AppPalette.ink, letterSpacing: -.35),
      ),
      const SizedBox(height: 9),
      Text(
        subtitle,
        style: const TextStyle(fontFamily: 'sans-serif', color: AppPalette.secondary, fontSize: 13, height: 1.55),
      ),
      const SizedBox(height: 20),
      Row(
        children: [
          Expanded(child: Container(height: 1, color: AppPalette.border)),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 11),
            child: Icon(Icons.diamond_outlined, size: 13, color: AppPalette.gold),
          ),
          Expanded(child: Container(height: 1, color: AppPalette.border)),
        ],
      ),
    ],
  );
}

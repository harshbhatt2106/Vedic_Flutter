import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';

/// Shared entrance-animation and skeleton-loading widgets reused across the
/// redesigned Admin screens, so lists/cards reveal with a consistent,
/// lightweight fade+slide instead of popping in, and loading states show a
/// shimmer shaped like the real content instead of a bare spinner.

/// Fade+slide-in entrance. Each instance owns a short-lived
/// [AnimationController] that only exists while it is mounted, so wrapping
/// lazily-built list rows (e.g. inside a `SliverList.builder`) in this stays
/// cheap even for very large lists — only visible rows pay for it.
class AdminFadeIn extends StatefulWidget {
  const AdminFadeIn({super.key, required this.child, this.delay = Duration.zero});
  final Widget child;
  final Duration delay;

  @override
  State<AdminFadeIn> createState() => _AdminFadeInState();
}

class _AdminFadeInState extends State<AdminFadeIn> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 280));
    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      Future.delayed(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, .04), end: Offset.zero).animate(curved),
        child: widget.child,
      ),
    );
  }
}

/// Shimmering placeholder box, shaped like the real content it stands in
/// for (a card, a tile) so the swap from loading to loaded doesn't jump.
class AdminShimmer extends StatefulWidget {
  const AdminShimmer({super.key, this.height, this.width, this.borderRadius = 14});
  final double? height;
  final double? width;
  final double borderRadius;

  @override
  State<AdminShimmer> createState() => _AdminShimmerState();
}

class _AdminShimmerState extends State<AdminShimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        // easeInOut, not a linear sweep, so the highlight settles at each
        // end instead of visibly snapping back at the start of every loop.
        final t = Curves.easeInOut.transform(_controller.value);
        return Container(
          height: widget.height,
          width: widget.width,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: LinearGradient(
              begin: Alignment(-1.6 + 3.2 * t, -0.2),
              end: Alignment(-0.6 + 3.2 * t, 0.2),
              colors: [
                AppPalette.champagne.withValues(alpha: .38),
                AppPalette.surface,
                AppPalette.champagne.withValues(alpha: .62),
                AppPalette.surface,
                AppPalette.champagne.withValues(alpha: .38),
              ],
              stops: const [0, 0.35, 0.5, 0.65, 1],
            ),
          ),
        );
      },
    );
  }
}

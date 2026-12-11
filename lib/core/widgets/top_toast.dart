import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';

/// A brief confirmation banner that slides down from under the app bar and
/// dismisses itself, instead of a bottom SnackBar (easy to miss while a
/// hand covers the bottom of the screen) or a page reload.
void showTopToast(BuildContext context, String message, {bool success = true}) {
  final overlay = Overlay.of(context);
  final entry = OverlayEntry(
    builder: (context) => _TopToast(message: message, success: success),
  );
  overlay.insert(entry);
  Future.delayed(const Duration(milliseconds: 2400), entry.remove);
}

class _TopToast extends StatefulWidget {
  const _TopToast({required this.message, required this.success});
  final String message;
  final bool success;

  @override
  State<_TopToast> createState() => _TopToastState();
}

class _TopToastState extends State<_TopToast> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    reverseDuration: const Duration(milliseconds: 180),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.success ? const Color(0xFF287A55) : AppPalette.error;
    return Positioned(
      top: MediaQuery.of(context).padding.top + 8,
      left: 16,
      right: 16,
      child: SafeArea(
        bottom: false,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, -1), end: Offset.zero)
              .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic)),
          child: FadeTransition(
            opacity: _controller,
            child: Material(
              color: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: AppPalette.surface,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: color.withValues(alpha: .3)),
                  boxShadow: [BoxShadow(color: AppPalette.darkMaroon.withValues(alpha: .18), blurRadius: 16, offset: const Offset(0, 6))],
                ),
                child: Row(children: [
                  Icon(widget.success ? Icons.check_circle_rounded : Icons.error_outline_rounded, color: color, size: 20),
                  const SizedBox(width: 10),
                  Expanded(child: Text(widget.message, style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w600))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

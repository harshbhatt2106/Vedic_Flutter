import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_theme.dart';

/// Shared VedicVivah page header used by Admin and User destinations.
class BrandAppBar extends AppBar {
  BrandAppBar({
    required String title,
    Widget? leading,
    List<Widget>? actions,
    PreferredSizeWidget? bottom,
    bool automaticallyImplyLeading = true,
    double? titleSpacing,
    double toolbarHeight = 64,
  }) : super(
          backgroundColor: AppPalette.darkMaroon,
          foregroundColor: AppPalette.surface,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          systemOverlayStyle: const SystemUiOverlayStyle(
            statusBarColor: AppPalette.darkMaroon,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
          ),
          toolbarHeight: toolbarHeight,
          titleSpacing: titleSpacing,
          automaticallyImplyLeading: automaticallyImplyLeading,
          leading: leading,
          actions: actions,
          bottom: bottom ??
              PreferredSize(
                preferredSize: const Size.fromHeight(3),
                child: Container(
                  height: 3,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [AppPalette.gold, AppPalette.champagne, AppPalette.gold],
                    ),
                  ),
                ),
              ),
          iconTheme: const IconThemeData(color: AppPalette.surface, size: 22),
          actionsIconTheme:
              const IconThemeData(color: AppPalette.surface, size: 21),
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppPalette.champagne.withValues(alpha: .16),
                  border: Border.all(color: AppPalette.gold, width: 1.1),
                ),
                child: const Text(
                  'V',
                  style: TextStyle(
                    color: AppPalette.gold,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppPalette.surface,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .15,
                  ),
                ),
              ),
            ],
          ),
        );
}

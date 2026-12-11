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
          systemOverlayStyle: SystemUiOverlayStyle.light,
          toolbarHeight: toolbarHeight,
          titleSpacing: titleSpacing,
          automaticallyImplyLeading: automaticallyImplyLeading,
          leading: leading,
          actions: actions,
          bottom: bottom,
          iconTheme: const IconThemeData(color: AppPalette.surface, size: 22),
          actionsIconTheme:
              const IconThemeData(color: AppPalette.surface, size: 21),
          title: Text(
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
        );
}

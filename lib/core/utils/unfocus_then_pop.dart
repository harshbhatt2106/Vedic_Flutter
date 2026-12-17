import 'package:flutter/material.dart';

/// Closes a dialog/bottom-sheet route that contains a focused text field
/// without crashing with "'_dependents.isEmpty': is not true." in
/// framework.dart. Calling `FocusManager.instance.primaryFocus?.unfocus()`
/// immediately followed by `Navigator.pop()` in the same synchronous call is
/// NOT enough - both still land in the same frame, so the keyboard's hide
/// transition and the route's removal can still corrupt the focus/inherited-
/// widget tree together. Deferring the actual pop to the next frame (via
/// [WidgetsBinding.addPostFrameCallback]) lets the unfocus's own rebuild be
/// fully processed first, in its own frame, before the route is torn down.
void unfocusThenPop<T extends Object?>(BuildContext context, [T? result]) {
  FocusManager.instance.primaryFocus?.unfocus();
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (context.mounted) Navigator.of(context).pop(result);
  });
}

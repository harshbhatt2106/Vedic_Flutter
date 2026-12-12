import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';

/// Shared dimensions for every PremiumSelectField in the application.
/// Compact sizing is opt-in for genuinely dense filter/action layouts.
class PremiumSelectDimensions {
  const PremiumSelectDimensions._();

  static const double standardHeight = 56;
  static const double compactHeight = 50;
  static const double horizontalPadding = 15;
  static const double compactHorizontalPadding = 12;
  static const double standardFontSize = 13;
  static const double compactFontSize = 12;
  static const double iconSize = 21;
  static const double cornerRadius = 13;
}

/// A premium single-selection field. Small option sets use an anchored menu;
/// longer lists use a searchable, dismissible bottom sheet.
class PremiumSelectOption<T> {
  const PremiumSelectOption({
    required this.value,
    required this.label,
    this.subtitle,
  });

  final T value;
  final String label;
  final String? subtitle;
}

class PremiumSelectField<T> extends StatelessWidget {
  const PremiumSelectField({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.hintText,
    this.sheetTitle,
    this.searchHint,
    this.emptyText = 'No options available.',
    this.enabled = true,
    this.loading = false,
    this.searchable,
    this.errorText,
    this.helperText,
    this.compact = false,
  });

  final String label;
  final List<PremiumSelectOption<T>> options;
  final T? value;
  final ValueChanged<T?>? onChanged;
  final String? hintText;
  final String? sheetTitle;
  final String? searchHint;
  final String emptyText;
  final bool enabled;
  final bool loading;
  final bool? searchable;
  final String? errorText;
  final String? helperText;
  final bool compact;

  bool get _canOpen => enabled && !loading && onChanged != null;
  bool get _usesSearch => searchable ?? options.length > 7;

  Future<void> _open(BuildContext fieldContext) async {
    if (!_canOpen) return;
    FocusManager.instance.primaryFocus?.unfocus();

    final renderObject = fieldContext.findRenderObject();
    if (!_usesSearch && options.isNotEmpty && renderObject is RenderBox) {
      final topLeft = renderObject.localToGlobal(Offset.zero);
      final bottomRight = renderObject.localToGlobal(renderObject.size.bottomRight(Offset.zero));
      final mediaQuery = MediaQuery.of(fieldContext);
      final horizontalInsets = mediaQuery.padding.left + mediaQuery.padding.right;
      final availableWidth = math.max(1.0, mediaQuery.size.width - horizontalInsets - 24).toDouble();
      final menuWidth = math.min(renderObject.size.width, availableWidth).toDouble();
      final position = RelativeRect.fromRect(
        Rect.fromPoints(topLeft, bottomRight),
        Offset.zero & mediaQuery.size,
      );
      final selected = await showMenu<T>(
        context: fieldContext,
        position: position,
        color: AppPalette.surface,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: const BorderSide(color: AppPalette.border),
        ),
        constraints: BoxConstraints(
          minWidth: menuWidth,
          maxWidth: availableWidth,
          maxHeight: math.min(340.0, mediaQuery.size.height * .55).toDouble(),
        ),
        items: options.map((option) {
          final isSelected = option.value == value;
          return PopupMenuItem<T>(
            value: option.value,
            height: 50,
            child: _OptionTile(
              option: option,
              selected: isSelected,
              compact: compact,
            ),
          );
        }).toList(),
      );
      if (selected != null) onChanged!(selected);
      return;
    }

    final selected = await showModalBottomSheet<T>(
      context: fieldContext,
      isScrollControlled: true,
      useSafeArea: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PremiumSelectionSheet<T>(
        title: sheetTitle ?? 'Select $label',
        searchHint: searchHint ?? 'Search $label...',
        emptyText: emptyText,
        options: options,
        selectedValue: value,
        searchable: _usesSearch,
      ),
    );
    if (selected != null) onChanged!(selected);
  }

  @override
  Widget build(BuildContext context) {
    PremiumSelectOption<T>? selectedOption;
    for (final option in options) {
      if (option.value == value) {
        selectedOption = option;
        break;
      }
    }
    final canOpen = _canOpen;

    return Builder(
      builder: (fieldContext) => AnimatedOpacity(
        duration: const Duration(milliseconds: 160),
        opacity: enabled ? 1 : .62,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(PremiumSelectDimensions.cornerRadius),
            onTap: canOpen ? () => _open(fieldContext) : null,
            child: InputDecorator(
              isEmpty: selectedOption == null,
              decoration: InputDecoration(
                labelText: label,
                // Without this, an empty field rests its label at the same
                // spot as the placeholder instead of floating above it.
                floatingLabelBehavior: FloatingLabelBehavior.always,
                // No hintText here: the `child` Text below already renders
                // its own placeholder ("Choose an option" / hintText) when
                // nothing is selected. Setting hintText too made
                // InputDecorator draw a second, independent placeholder
                // string in the same spot - the two overlapped (e.g.
                // "Select Education level" over "Choose an option").
                helperText: helperText,
                errorText: errorText,
                enabled: enabled && !loading,
                isDense: true,
                constraints: BoxConstraints(
                  minHeight: compact
                      ? PremiumSelectDimensions.compactHeight
                      : PremiumSelectDimensions.standardHeight,
                ),
                // The floating label needs more room above the value than
                // below it once it moves out of the way on selection - equal
                // top/bottom padding left too little headroom in compact
                // mode and the label sat on top of the selected value's
                // text instead of floating clear of it.
                contentPadding: compact
                    ? const EdgeInsets.fromLTRB(
                        PremiumSelectDimensions.compactHorizontalPadding,
                        18,
                        PremiumSelectDimensions.compactHorizontalPadding,
                        8,
                      )
                    : EdgeInsets.symmetric(
                        horizontal: PremiumSelectDimensions.horizontalPadding,
                        vertical: 13,
                      ),
                suffixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                suffixIcon: loading
                    ? const Padding(
                        padding: EdgeInsets.all(13),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppPalette.gold,
                          ),
                        ),
                      )
                    : Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: PremiumSelectDimensions.iconSize,
                        color: canOpen ? AppPalette.maroon : AppPalette.secondary,
                      ),
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 150),
                child: Align(
                  key: ValueKey(selectedOption?.label ?? 'empty'),
                  alignment: Alignment.centerLeft,
                  child: Text(
                    selectedOption?.label ?? (hintText ?? 'Choose an option'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'sans-serif',
                      fontSize: compact
                          ? PremiumSelectDimensions.compactFontSize
                          : PremiumSelectDimensions.standardFontSize,
                      fontWeight: selectedOption == null ? FontWeight.w400 : FontWeight.w600,
                      color: selectedOption == null ? AppPalette.secondary : AppPalette.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PremiumSelectionSheet<T> extends StatefulWidget {
  const _PremiumSelectionSheet({
    required this.title,
    required this.searchHint,
    required this.emptyText,
    required this.options,
    required this.selectedValue,
    required this.searchable,
  });

  final String title;
  final String searchHint;
  final String emptyText;
  final List<PremiumSelectOption<T>> options;
  final T? selectedValue;
  final bool searchable;

  @override
  State<_PremiumSelectionSheet<T>> createState() => _PremiumSelectionSheetState<T>();
}

class _PremiumSelectionSheetState<T> extends State<_PremiumSelectionSheet<T>> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final visible = query.isEmpty
        ? widget.options
        : widget.options.where((option) {
            return option.label.toLowerCase().contains(query) ||
                (option.subtitle?.toLowerCase().contains(query) ?? false);
          }).toList();

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .82),
        decoration: const BoxDecoration(
          color: AppPalette.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 11, 18, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppPalette.border,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
                const SizedBox(height: 15),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppPalette.darkMaroon,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, color: AppPalette.secondary),
                    ),
                  ],
                ),
                if (widget.searchable) ...[
                  const SizedBox(height: 7),
                  TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _query = value),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: widget.searchHint,
                      prefixIcon: const Icon(Icons.search_rounded, color: AppPalette.gold),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                      filled: true,
                      fillColor: AppPalette.background,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Flexible(
                  child: visible.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.search_off_rounded, size: 32, color: AppPalette.gold),
                              const SizedBox(height: 9),
                              Text(
                                query.isEmpty ? widget.emptyText : 'No matching options found.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontFamily: 'sans-serif',
                                  fontSize: 12,
                                  color: AppPalette.secondary,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                          itemCount: visible.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 5),
                          itemBuilder: (context, index) {
                            final option = visible[index];
                            final selected = option.value == widget.selectedValue;
                            return Material(
                              color: selected
                                  ? AppPalette.champagne.withValues(alpha: .42)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => Navigator.of(context).pop(option.value),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
                                  child: _OptionTile(
                                    option: option,
                                    selected: selected,
                                    compact: false,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OptionTile<T> extends StatelessWidget {
  const _OptionTile({
    required this.option,
    required this.selected,
    required this.compact,
  });

  final PremiumSelectOption<T> option;
  final bool selected;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                option.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'sans-serif',
                  fontSize: compact ? 12 : 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? AppPalette.darkMaroon : AppPalette.ink,
                ),
              ),
              if (option.subtitle != null) ...[
                const SizedBox(height: 3),
                Text(
                  option.subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'sans-serif',
                    fontSize: 10,
                    color: AppPalette.secondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (selected)
          const Icon(Icons.check_circle_rounded, size: 18, color: AppPalette.maroon)
        else
          const SizedBox(width: 18),
      ],
    );
  }
}

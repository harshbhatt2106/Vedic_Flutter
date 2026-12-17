import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/errors/friendly_error_message.dart';
import '../../../../core/utils/unfocus_then_pop.dart';

Future<String?> showNamePrompt(
  BuildContext context, {
  required String title,
  required String message,
  String initialValue = '',
  required int maxLength,
}) async {
  final controller = TextEditingController(text: initialValue);
  final result = await showDialog<String>(
    context: context,
    builder: (dialogContext) => PopScope(
      // Covers the Android back button and tapping the barrier outside the
      // dialog too - not just the Cancel/Save buttons below - since any of
      // those closing the dialog while its TextField still holds the keyboard
      // focus can otherwise crash with "'_dependents.isEmpty': is not true."
      // Unfocusing first lets the keyboard's hide settle as its own frame
      // instead of racing the dialog's removal in the same one.
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        unfocusThenPop(dialogContext);
      },
      child: AlertDialog(
        backgroundColor: AppPalette.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: const TextStyle(color: AppPalette.darkMaroon, fontWeight: FontWeight.w700)),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: maxLength,
          decoration: InputDecoration(hintText: message, counterStyle: const TextStyle(color: AppPalette.secondary)),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
        actions: [
          TextButton(onPressed: () => unfocusThenPop(dialogContext), child: const Text('Cancel')),
          FilledButton(onPressed: () => unfocusThenPop(dialogContext, controller.text), child: const Text('Save')),
        ],
      ),
    ),
  );
  controller.dispose();
  if (result == null) return null;
  final trimmed = result.trim();
  if (trimmed.isEmpty) {
    if (context.mounted) await showSimpleAlert(context, title: 'Master Data', message: 'Name is required.');
    return null;
  }
  return trimmed;
}

Future<String?> showRenameToggleSheet(BuildContext context, {required String itemName, required bool isActive}) {
  final toggleLabel = isActive ? 'Deactivate' : 'Activate';
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: AppPalette.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 38, height: 4, decoration: BoxDecoration(color: AppPalette.border, borderRadius: BorderRadius.circular(8))),
          const SizedBox(height: 18),
          Align(alignment: Alignment.centerLeft, child: Text(itemName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppPalette.darkMaroon))),
          const SizedBox(height: 12),
          _ActionSheetTile(icon: Icons.edit_outlined, title: 'Rename', onTap: () => Navigator.pop(sheetContext, 'rename')),
          _ActionSheetTile(icon: isActive ? Icons.pause_circle_outline : Icons.check_circle_outline, title: toggleLabel, onTap: () => Navigator.pop(sheetContext, 'toggle')),
          _ActionSheetTile(icon: Icons.close, title: 'Cancel', onTap: () => Navigator.pop(sheetContext, null)),
        ]),
      ),
    ),
  );
}

class _ActionSheetTile extends StatelessWidget {
  const _ActionSheetTile({required this.icon, required this.title, required this.onTap});
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 10),
        leading: Icon(icon, color: AppPalette.maroon, size: 20),
        title: Text(title, style: const TextStyle(fontFamily: 'sans-serif', fontWeight: FontWeight.w600, color: AppPalette.ink)),
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      );
}

Future<void> confirmAndDelete(
  BuildContext context, {
  required String title,
  required String message,
  required String actionLabel,
  required String successMessage,
  required Future<void> Function() delete,
  required Future<void> Function() reload,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppPalette.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(title, style: const TextStyle(color: AppPalette.darkMaroon, fontWeight: FontWeight.w700)),
      content: Text(message, style: const TextStyle(height: 1.45, color: AppPalette.secondary)),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppPalette.error),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(actionLabel),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  try {
    await delete();
    // The calling screen may have been navigated away from (and disposed)
    // while delete() was in flight - reload() closures commonly touch that
    // State's own fields/controllers/setState, which throws once disposed.
    if (!context.mounted) return;
    await reload();
    if (context.mounted) await showSimpleAlert(context, title: 'Master Data', message: successMessage);
  } catch (error) {
    if (context.mounted) {
      await showSimpleAlert(context, title: 'Unable to delete', message: friendlyErrorMessage(error));
    }
  }
}

Future<void> showSimpleAlert(BuildContext context, {required String title, required String message}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppPalette.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(title, style: const TextStyle(color: AppPalette.darkMaroon, fontWeight: FontWeight.w700)),
      content: Text(message, style: const TextStyle(height: 1.45, color: AppPalette.secondary)),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
    ),
  );
}

class MasterDataRow extends StatelessWidget {
  const MasterDataRow({
    super.key,
    required this.name,
    required this.isActive,
    this.isSelected = false,
    this.onTap,
    this.onToggleActive,
    this.onEdit,
    this.onDelete,
    this.deleteIcon = Icons.delete_outline,
  });

  final String name;
  final bool isActive;
  final bool isSelected;
  final VoidCallback? onTap;
  final ValueChanged<bool>? onToggleActive;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final IconData deleteIcon;

  @override
  Widget build(BuildContext context) {
    final statusColor = isActive ? const Color(0xFF397451) : AppPalette.error;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isSelected ? const Color(0xFFFFF8EF) : AppPalette.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: isSelected ? AppPalette.gold.withValues(alpha: .7) : AppPalette.border),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(13, 9, 7, 9),
            child: Row(children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppPalette.champagne.withValues(alpha: .55), borderRadius: BorderRadius.circular(10)),
                child: Icon(onTap == null ? Icons.list_alt_rounded : Icons.chevron_right_rounded, color: AppPalette.maroon, size: 19),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 13, height: 1.3, fontWeight: FontWeight.w700, color: AppPalette.ink)),
                  const SizedBox(height: 4),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 6, height: 6, decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle)),
                    const SizedBox(width: 5),
                    Text(isActive ? 'Active' : 'Inactive', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, fontWeight: FontWeight.w600, color: statusColor)),
                  ]),
                ]),
              ),
              if (onToggleActive != null)
                Transform.scale(
                  scale: .82,
                  child: Switch.adaptive(
                    value: isActive,
                    activeTrackColor: AppPalette.maroon,
                    onChanged: onToggleActive,
                  ),
                ),
              if (onEdit != null)
                IconButton(
                  tooltip: 'Edit $name',
                  visualDensity: VisualDensity.compact,
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18, color: AppPalette.maroon),
                ),
              if (onDelete != null)
                IconButton(
                  tooltip: 'Delete $name',
                  visualDensity: VisualDensity.compact,
                  onPressed: onDelete,
                  icon: Icon(deleteIcon, size: 18, color: AppPalette.error),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

class MasterDataSearchHeader extends StatelessWidget {
  const MasterDataSearchHeader({super.key, required this.controller, required this.hint, required this.onAdd, required this.addLabel, this.onChanged});
  final TextEditingController controller;
  final String hint;
  final VoidCallback onAdd;
  final String addLabel;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final addButton = FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: AppPalette.darkMaroon,
          foregroundColor: AppPalette.surface,
          minimumSize: const Size(0, 50),
          padding: const EdgeInsets.symmetric(horizontal: 15),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        onPressed: onAdd,
        icon: const Icon(Icons.add_rounded, size: 18),
        label: Text(addLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 12, fontWeight: FontWeight.w700)),
      );
      final search = TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: const Icon(Icons.search_rounded, size: 19, color: AppPalette.gold),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: () {
                    controller.clear();
                    onChanged?.call('');
                  },
                  icon: const Icon(Icons.close, size: 17),
                ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          filled: true,
          fillColor: AppPalette.surface,
        ),
      );
      if (constraints.maxWidth < 430) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          search,
          const SizedBox(height: 9),
          Align(alignment: Alignment.centerRight, child: addButton),
        ]);
      }
      return Row(children: [Expanded(child: search), const SizedBox(width: 10), addButton]);
    });
  }
}

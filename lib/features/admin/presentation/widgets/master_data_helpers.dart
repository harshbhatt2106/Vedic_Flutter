import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';

/// Shared dialogs/row widgets reused across the Master Data tabs
/// (Locations, Community, Mother Tongues/Hobbies/Habits, Education &
/// Career), mirroring AppDialog.PromptAsync / AppDialog.ActionSheetAsync /
/// DisplayAlertAsync usage in the matching MAUI pages.

/// Mirrors PromptNameAsync: returns null if cancelled, otherwise a
/// non-empty trimmed name. Shows "Name is required." itself on blank submit
/// (matching MAUI) rather than letting the caller re-prompt.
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
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLength: maxLength,
        decoration: InputDecoration(hintText: message),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text), child: const Text('Save')),
      ],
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

/// Mirrors AppDialog.ActionSheetAsync(this, name, "Cancel", "Rename", toggleLabel).
/// Returns 'rename', 'toggle' or null.
Future<String?> showRenameToggleSheet(BuildContext context, {required String itemName, required bool isActive}) {
  final toggleLabel = isActive ? 'Deactivate' : 'Activate';
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: AppPalette.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
    builder: (sheetContext) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(itemName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        ),
        const Divider(height: 1, color: AppPalette.border),
        ListTile(title: const Text('Rename'), onTap: () => Navigator.pop(sheetContext, 'rename')),
        ListTile(title: Text(toggleLabel), onTap: () => Navigator.pop(sheetContext, 'toggle')),
        ListTile(title: const Text('Cancel'), onTap: () => Navigator.pop(sheetContext, null)),
      ]),
    ),
  );
}

/// Mirrors ConfirmDeleteAsync: confirm dialog with the given message/action
/// label, calls [delete] then [reload] then shows [successMessage]; on
/// failure shows the error in an "Unable to delete" dialog. Returns nothing
/// — all side effects happen inside.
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
      title: Text(title),
      content: Text(message),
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
    await reload();
    if (context.mounted) await showSimpleAlert(context, title: 'Master Data', message: successMessage);
  } catch (error) {
    if (context.mounted) {
      await showSimpleAlert(context, title: 'Unable to delete', message: error.toString().replaceFirst('ApiException: ', ''));
    }
  }
}

Future<void> showSimpleAlert(BuildContext context, {required String title, required String message}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
    ),
  );
}

/// A single master-data row: name + active chip + optional active switch +
/// optional edit/delete buttons. Mirrors BuildRow / BuildSimpleRow /
/// BuildChildRow / BuildRecordRow across the MAUI master-data pages.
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
    return Material(
      color: isSelected ? const Color(0xFFFAF0E8) : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(children: [
            Container(width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, color: isActive ? const Color(0xFF2D6A3F) : const Color(0xFF8B3240))),
            const SizedBox(width: 8),
            Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14), maxLines: 2, overflow: TextOverflow.ellipsis)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: isActive ? const Color(0xFFEDF7EF) : const Color(0xFFFDF3F4), borderRadius: BorderRadius.circular(7)),
              child: Text(isActive ? 'Active' : 'Inactive', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, fontWeight: FontWeight.w700, color: isActive ? const Color(0xFF2D6A3F) : const Color(0xFF8B3240))),
            ),
            if (onToggleActive != null)
              Switch(value: isActive, activeColor: const Color(0xFF16A34A), onChanged: onToggleActive),
            if (onEdit != null)
              IconButton(onPressed: onEdit, icon: const Icon(Icons.edit_outlined, size: 18, color: AppPalette.darkMaroon)),
            if (onDelete != null)
              IconButton(onPressed: onDelete, icon: Icon(deleteIcon, size: 18, color: const Color(0xFF9B4650))),
          ]),
        ),
      ),
    );
  }
}

class MasterDataSearchHeader extends StatelessWidget {
  const MasterDataSearchHeader({super.key, required this.controller, required this.hint, required this.onAdd, required this.addLabel});
  final TextEditingController controller;
  final String hint;
  final VoidCallback onAdd;
  final String addLabel;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Expanded(
        child: TextField(
          controller: controller,
          decoration: InputDecoration(hintText: hint, prefixIcon: const Icon(Icons.search, size: 18)),
        ),
      ),
      const SizedBox(width: 8),
      FilledButton.icon(onPressed: onAdd, icon: const Icon(Icons.add, size: 16), label: Text(addLabel)),
    ]);
  }
}

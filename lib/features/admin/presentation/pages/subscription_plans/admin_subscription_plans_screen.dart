import 'package:flutter/material.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../data/models/admin_subscription_plan.dart';

/// Mirrors AdminSubscriptionPlansPage.xaml.cs / SubscriptionPlansService.cs:
/// GET subscription-plans/admin/all, GET subscription-plans/admin/stats,
/// POST subscription-plans/admin, PUT subscription-plans/admin/{id},
/// DELETE subscription-plans/admin/{id}.
/// The edit/create form only exposes Name, Short description, Description,
/// Price, Duration, Display order and Active — Features and IsFeatured are
/// not editable in MAUI's sheet either; existing values are passed through
/// unchanged on update, and default to [] / false on create.
class AdminSubscriptionPlansScreen extends StatefulWidget {
  const AdminSubscriptionPlansScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<AdminSubscriptionPlansScreen> createState() => _AdminSubscriptionPlansScreenState();
}

class _AdminSubscriptionPlansScreenState extends State<AdminSubscriptionPlansScreen> {
  bool _loading = true;
  String? _error;
  List<AdminSubscriptionPlan> _plans = [];
  AdminSubscriptionStats _stats = AdminSubscriptionStats.empty();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.apiClient.get('subscription-plans/admin/all', authenticated: true),
        widget.apiClient.get('subscription-plans/admin/stats', authenticated: true),
      ]);
      final plansRaw = results[0]['data'];
      final plans = plansRaw is List
          ? plansRaw.whereType<Map>().map((item) => AdminSubscriptionPlan.fromJson(Map<String, dynamic>.from(item))).toList()
          : <AdminSubscriptionPlan>[];
      final statsRaw = results[1]['data'];
      final stats = statsRaw is Map ? AdminSubscriptionStats.fromJson(Map<String, dynamic>.from(statsRaw)) : AdminSubscriptionStats.empty();
      if (!mounted) return;
      setState(() {
        _plans = plans;
        _stats = stats;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString().replaceFirst('ApiException: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _deletePlan(AdminSubscriptionPlan plan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Plan'),
        content: Text("Remove '${plan.name}'? This cannot be undone."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppPalette.error),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.apiClient.delete('subscription-plans/admin/${plan.id}', authenticated: true);
      if (!mounted) return;
      await _load();
    } catch (error) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Error'),
          content: Text(error.toString().replaceFirst('ApiException: ', '')),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
        ),
      );
    }
  }

  Future<void> _openEditSheet(AdminSubscriptionPlan? existing) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppPalette.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheetContext) => _PlanEditorSheet(apiClient: widget.apiClient, existing: existing),
    );
    if (saved == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppPalette.maroon,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          const Text('MONETIZATION', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, letterSpacing: 1.8, color: AppPalette.gold, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Row(children: [
            Expanded(child: Text('Subscription plans', style: Theme.of(context).textTheme.headlineMedium)),
            FilledButton.icon(
              onPressed: () => _openEditSheet(null),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('New plan'),
            ),
          ]),
          const SizedBox(height: 14),
          if (_loading && _plans.isEmpty)
            const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: AppPalette.maroon))),
          if (!_loading && _error != null)
            _StateCard(message: _error!, action: TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Try again'))),
          if (!_loading && _error == null) ...[
            Row(children: [
              Expanded(child: _StatTile(label: 'Active Plans', value: '${_stats.activePlans}', sub: 'Visible')),
              const SizedBox(width: 8),
              Expanded(child: _StatTile(label: 'Trial Days', value: '${_stats.trialDurationDays}', sub: 'Free')),
              const SizedBox(width: 8),
              Expanded(child: _StatTile(label: 'On Trial', value: '${_stats.trialUsers}', sub: 'Members')),
              const SizedBox(width: 8),
              Expanded(child: _StatTile(label: 'Subscribed', value: '${_stats.subscribedUsers}', sub: 'Paid')),
            ]),
            const SizedBox(height: 16),
            if (_plans.isEmpty)
              const _StateCard(message: 'No subscription plans yet.')
            else
              ..._plans.map((plan) => _PlanCard(plan: plan, onEdit: () => _openEditSheet(plan), onDelete: () => _deletePlan(plan))),
          ],
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value, required this.sub});
  final String label;
  final String value;
  final String sub;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
        decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppPalette.border)),
        child: Column(children: [
          Text(label, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 9, color: AppPalette.secondary), textAlign: TextAlign.center),
          const SizedBox(height: 3),
          Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppPalette.darkMaroon)),
          Text(sub, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 9, color: AppPalette.gold)),
        ]),
      );
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan, required this.onEdit, required this.onDelete});
  final AdminSubscriptionPlan plan;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final badgeColor = plan.isActive ? const Color(0xFF2E7D32) : AppPalette.secondary;
    final badgeBg = plan.isActive ? const Color(0xFFE8F5E9) : const Color(0xFFF5F0EC);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppPalette.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(plan.name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppPalette.ink)),
            Text(plan.shortDescription, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.secondary)),
          ])),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(8)),
            child: Text(plan.isActive ? 'Active' : 'Inactive', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, fontWeight: FontWeight.w700, color: badgeColor)),
          ),
        ]),
        const SizedBox(height: 10),
        Text('₹${plan.price.toStringAsFixed(0)} / ${plan.durationMonths}m', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppPalette.darkMaroon)),
        const SizedBox(height: 4),
        Text('${plan.subscriberCount} subscriber${plan.subscriberCount == 1 ? '' : 's'}', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.gold)),
        const SizedBox(height: 10),
        Row(children: [
          OutlinedButton(onPressed: onEdit, child: const Text('Edit')),
          const SizedBox(width: 10),
          OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: AppPalette.error, side: const BorderSide(color: Color(0xFFE3B4B8))),
            onPressed: onDelete,
            child: const Text('Delete'),
          ),
        ]),
      ]),
    );
  }
}

class _StateCard extends StatelessWidget {
  const _StateCard({required this.message, this.action});
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppPalette.border)),
        child: Column(children: [
          const Icon(Icons.workspace_premium_outlined, size: 30, color: AppPalette.gold),
          const SizedBox(height: 9),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'sans-serif', color: AppPalette.secondary, fontSize: 12)),
          if (action != null) action!,
        ]),
      );
}

class _PlanEditorSheet extends StatefulWidget {
  const _PlanEditorSheet({required this.apiClient, this.existing});
  final ApiClient apiClient;
  final AdminSubscriptionPlan? existing;

  @override
  State<_PlanEditorSheet> createState() => _PlanEditorSheetState();
}

class _PlanEditorSheetState extends State<_PlanEditorSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _shortDescController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _priceController;
  late final TextEditingController _monthsController;
  late final TextEditingController _displayOrderController;
  late bool _isActive;
  String? _error;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameController = TextEditingController(text: e?.name ?? '');
    _shortDescController = TextEditingController(text: e?.shortDescription ?? '');
    _descriptionController = TextEditingController(text: e?.description ?? '');
    _priceController = TextEditingController(text: e == null ? '0' : e.price.toStringAsFixed(e.price % 1 == 0 ? 0 : 2));
    _monthsController = TextEditingController(text: '${e?.durationMonths ?? 12}');
    _displayOrderController = TextEditingController(text: '${e?.displayOrder ?? 0}');
    _isActive = e?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _shortDescController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _monthsController.dispose();
    _displayOrderController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _nameController.text.trim();
    final shortDesc = _shortDescController.text.trim();
    if (name.isEmpty || shortDesc.isEmpty) {
      setState(() => _error = 'Name and short description are required.');
      return;
    }
    final price = double.tryParse(_priceController.text.trim());
    if (price == null || price < 0) {
      setState(() => _error = 'Price must be 0 or more.');
      return;
    }
    final months = int.tryParse(_monthsController.text.trim());
    if (months == null || months < 1 || months > 60) {
      setState(() => _error = 'Duration must be between 1 and 60 months.');
      return;
    }
    final orderText = _displayOrderController.text.trim();
    final order = orderText.isEmpty ? 0 : int.tryParse(orderText);
    if (order == null || order < 0) {
      setState(() => _error = 'Display order must be 0 or more.');
      return;
    }
    final description = _descriptionController.text.trim().isEmpty ? null : _descriptionController.text.trim();

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final body = {
        'name': name,
        'shortDescription': shortDesc,
        'description': description,
        'price': price,
        'durationMonths': months,
        'features': widget.existing?.features ?? const <String>[],
        'isActive': _isActive,
        'isFeatured': widget.existing?.isFeatured ?? false,
        'displayOrder': order,
      };
      if (_isEdit) {
        await widget.apiClient.put('subscription-plans/admin/${widget.existing!.id}', body: body, authenticated: true);
      } else {
        await widget.apiClient.post('subscription-plans/admin', body: body, authenticated: true);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        // MAUI shows a generic message here regardless of the server's actual error.
        _error = 'Failed to save plan. Please try again.';
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: AppPalette.border, borderRadius: BorderRadius.circular(5)))),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(child: Text(_isEdit ? 'Edit Plan' : 'New Plan', style: Theme.of(context).textTheme.titleLarge)),
              IconButton(onPressed: () => Navigator.of(context).pop(false), icon: const Icon(Icons.close)),
            ]),
            const SizedBox(height: 10),
            TextField(controller: _nameController, decoration: const InputDecoration(labelText: 'Plan Name *', hintText: 'e.g. Silver, Gold, Platinum')),
            const SizedBox(height: 10),
            TextField(controller: _displayOrderController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Display Order')),
            const SizedBox(height: 10),
            TextField(controller: _shortDescController, decoration: const InputDecoration(labelText: 'Short Description *', hintText: 'Short tagline shown under the plan name')),
            const SizedBox(height: 10),
            TextField(controller: _descriptionController, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Detailed Description')),
            const SizedBox(height: 10),
            TextField(controller: _priceController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price (₹)')),
            const SizedBox(height: 10),
            TextField(controller: _monthsController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Duration (months)')),
            const SizedBox(height: 10),
            Row(children: [
              const Text('Plan is Active', style: TextStyle(fontWeight: FontWeight.w600)),
              const Spacer(),
              Switch(value: _isActive, activeColor: AppPalette.darkMaroon, onChanged: (v) => setState(() => _isActive = v)),
            ]),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: AppPalette.error, fontSize: 12)),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppPalette.champagne))
                    : Text(_isEdit ? 'Save Changes' : 'Create Plan'),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

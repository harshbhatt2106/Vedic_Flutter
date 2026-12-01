import 'package:flutter/material.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../data/models/admin_privacy_policy.dart';

/// Mirrors AdminPrivacyPoliciesPage.xaml.cs + PrivacyPolicyService.cs:
/// GET /admin/privacy-policies, POST /admin/privacy-policies { title, details },
/// PUT /admin/privacy-policies/{id} { title, details },
/// POST /admin/privacy-policies/{id}/publish {}.
/// Validation: title required, max 200 chars; details required (non-empty).
/// Published policies cannot be edited or re-published. No delete action exists.
class AdminPrivacyPolicyScreen extends StatefulWidget {
  const AdminPrivacyPolicyScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<AdminPrivacyPolicyScreen> createState() => _AdminPrivacyPolicyScreenState();
}

class _AdminPrivacyPolicyScreenState extends State<AdminPrivacyPolicyScreen> {
  bool _loading = true;
  String? _error;
  List<AdminPrivacyPolicy> _policies = [];

  String? _editingPolicyId;
  final _titleController = TextEditingController();
  final _detailsController = TextEditingController();
  String? _editorError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _detailsController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await widget.apiClient.get('/admin/privacy-policies', authenticated: true);
      final raw = response['data'];
      final items = raw is List
          ? raw.whereType<Map>().map((item) => AdminPrivacyPolicy.fromJson(Map<String, dynamic>.from(item))).toList()
          : <AdminPrivacyPolicy>[];
      if (!mounted) return;
      setState(() {
        _policies = items;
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

  void _beginEdit(AdminPrivacyPolicy policy) {
    if (policy.isPublished) return;
    setState(() {
      _editingPolicyId = policy.id;
      _titleController.text = policy.title;
      _detailsController.text = policy.details;
      _editorError = null;
    });
  }

  void _clearEditor() {
    setState(() {
      _editingPolicyId = null;
      _titleController.clear();
      _detailsController.clear();
      _editorError = null;
    });
  }

  Future<void> _saveDraft() async {
    if (_saving) return;
    final title = _titleController.text.trim();
    final details = _detailsController.text.trim();
    if (title.isEmpty || title.length > 200 || details.isEmpty) {
      setState(() => _editorError = 'Enter a title (maximum 200 characters) and complete policy content.');
      return;
    }

    setState(() {
      _saving = true;
      _editorError = null;
    });
    try {
      final path = _editingPolicyId == null ? '/admin/privacy-policies' : '/admin/privacy-policies/$_editingPolicyId';
      if (_editingPolicyId == null) {
        await widget.apiClient.post(path, body: {'title': title, 'details': details}, authenticated: true);
      } else {
        await widget.apiClient.put(path, body: {'title': title, 'details': details}, authenticated: true);
      }
      if (!mounted) return;
      _clearEditor();
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() => _editorError = error.toString().replaceFirst('ApiException: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _publish(AdminPrivacyPolicy policy) async {
    if (_saving || policy.isPublished) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Publish Privacy Policy'),
        content: Text('Publish "${policy.title}"? Users who have not accepted this policy will be asked to review it.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Publish')),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _saving = true);
    try {
      await widget.apiClient.post('/admin/privacy-policies/${policy.id}/publish', body: const {}, authenticated: true);
      if (!mounted) return;
      await _load();
    } catch (error) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Unable to publish'),
          content: Text(error.toString().replaceFirst('ApiException: ', '')),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _date(DateTime? value) {
    if (value == null) return '';
    final date = value.toLocal();
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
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
          const Text('LEGAL', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, letterSpacing: 1.8, color: AppPalette.gold, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text('Privacy policies', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 16),
          _buildEditor(),
          const SizedBox(height: 18),
          if (_loading && _policies.isEmpty)
            const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: AppPalette.maroon))),
          if (!_loading && _error != null)
            _StateCard(message: _error!, action: TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Try again'))),
          if (!_loading && _error == null && _policies.isEmpty)
            const _StateCard(message: 'No Privacy Policies have been created yet.'),
          if (_policies.isNotEmpty)
            ..._policies.map((policy) => _PolicyCard(
                  policy: policy,
                  dateLabel: policy.isPublished && policy.publishedAtUtc != null
                      ? 'Published ${_date(policy.publishedAtUtc)}'
                      : 'Created ${_date(policy.createdAtUtc)}',
                  onEdit: () => _beginEdit(policy),
                  onPublish: () => _publish(policy),
                )),
        ],
      ),
    );
  }

  Widget _buildEditor() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppPalette.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_editingPolicyId == null ? 'Create policy draft' : 'Edit policy draft', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 12),
        TextField(
          controller: _titleController,
          maxLength: 200,
          decoration: const InputDecoration(labelText: 'Title'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _detailsController,
          minLines: 4,
          maxLines: 8,
          decoration: const InputDecoration(labelText: 'Policy content'),
        ),
        if (_editorError != null) ...[
          const SizedBox(height: 8),
          Text(_editorError!, style: const TextStyle(color: AppPalette.error, fontSize: 12)),
        ],
        const SizedBox(height: 12),
        Row(children: [
          if (_editingPolicyId != null) ...[
            OutlinedButton(onPressed: _saving ? null : _clearEditor, child: const Text('Clear')),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: FilledButton(
              onPressed: _saving ? null : _saveDraft,
              child: _saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppPalette.champagne))
                  : const Text('Save draft'),
            ),
          ),
        ]),
      ]),
    );
  }
}

class _PolicyCard extends StatelessWidget {
  const _PolicyCard({required this.policy, required this.dateLabel, required this.onEdit, required this.onPublish});
  final AdminPrivacyPolicy policy;
  final String dateLabel;
  final VoidCallback onEdit;
  final VoidCallback onPublish;

  @override
  Widget build(BuildContext context) {
    final statusColor = policy.isPublished ? const Color(0xFF2E7D32) : const Color(0xFFA17B59);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppPalette.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(policy.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppPalette.darkMaroon))),
          Text(policy.isPublished ? 'PUBLISHED' : 'DRAFT', style: TextStyle(fontFamily: 'sans-serif', fontSize: 9, fontWeight: FontWeight.w700, color: statusColor)),
        ]),
        const SizedBox(height: 8),
        Text(policy.details, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary)),
        const SizedBox(height: 8),
        Text(dateLabel, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: Color(0xFFA17B59))),
        if (!policy.isPublished) ...[
          const SizedBox(height: 8),
          Row(children: [
            TextButton(onPressed: onEdit, child: const Text('Edit draft')),
            const SizedBox(width: 6),
            FilledButton(onPressed: onPublish, child: const Text('Publish')),
          ]),
        ],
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
          const Icon(Icons.policy_outlined, size: 30, color: AppPalette.gold),
          const SizedBox(height: 9),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'sans-serif', color: AppPalette.secondary, fontSize: 12)),
          if (action != null) action!,
        ]),
      );
}

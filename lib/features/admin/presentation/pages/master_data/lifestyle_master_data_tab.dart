import 'package:flutter/material.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../data/models/admin_master_item.dart';
import '../../widgets/master_data_helpers.dart';
import '../../../../../core/errors/friendly_error_message.dart';

/// Mirrors AdminHobbiesHabitsPage.xaml.cs / AdminHobbiesHabitsService
/// (AdminManagementServices.cs): three independent flat lists —
/// GET/POST/PUT/DELETE /reference-data/admin/mother-tongues, /hobbies,
/// /habits. Name max length 200. Delete confirm/success text matches
/// MAUI's "Records referenced elsewhere cannot be deleted." wording.
///
/// Note: the web-sourced feature inventory only lists "Mother Tongues" as
/// a Master Data sub-tab; MAUI's source additionally manages Hobbies and
/// Habits reference data here. Both are implemented since MAUI is the
/// authoritative source for this pass.
class LifestyleMasterDataTab extends StatefulWidget {
  const LifestyleMasterDataTab({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<LifestyleMasterDataTab> createState() => _LifestyleMasterDataTabState();
}

class _LifestyleMasterDataTabState extends State<LifestyleMasterDataTab> with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 2),
        child: Container(
          decoration: BoxDecoration(color: AppPalette.background, borderRadius: BorderRadius.circular(13), border: Border.all(color: AppPalette.border)),
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            dividerColor: Colors.transparent,
            indicatorSize: TabBarIndicatorSize.tab,
            indicator: BoxDecoration(color: AppPalette.darkMaroon, borderRadius: BorderRadius.circular(10)),
            labelColor: AppPalette.surface,
            unselectedLabelColor: AppPalette.secondary,
            labelStyle: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, fontWeight: FontWeight.w700),
            unselectedLabelStyle: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, fontWeight: FontWeight.w600),
            padding: const EdgeInsets.all(4),
            tabs: const [Tab(height: 40, text: 'Mother Tongue'), Tab(height: 40, text: 'Hobby'), Tab(height: 40, text: 'Habit')],
          ),
        ),
      ),
      const SizedBox(height: 10),
      Expanded(
        child: TabBarView(
          controller: _tabController,
          children: [
            _FlatListPanel(
              apiClient: widget.apiClient,
              listPath: '/reference-data/admin/mother-tongues',
              singular: 'Mother Tongue',
              hint: 'Search mother tongues…',
            ),
            _FlatListPanel(
              apiClient: widget.apiClient,
              listPath: '/reference-data/admin/hobbies',
              singular: 'Hobby',
              hint: 'Search hobbies…',
            ),
            _FlatListPanel(
              apiClient: widget.apiClient,
              listPath: '/reference-data/admin/habits',
              singular: 'Habit',
              hint: 'Search habits…',
            ),
          ],
        ),
      ),
    ]);
  }
}

class _FlatListPanel extends StatefulWidget {
  const _FlatListPanel({required this.apiClient, required this.listPath, required this.singular, required this.hint});
  final ApiClient apiClient;
  final String listPath;
  final String singular;
  final String hint;

  @override
  State<_FlatListPanel> createState() => _FlatListPanelState();
}

class _FlatListPanelState extends State<_FlatListPanel> {
  static const _maxLength = 200;

  bool _loading = true;
  String? _error;
  List<AdminMasterItem> _items = [];
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await widget.apiClient.get(widget.listPath, authenticated: true);
      final raw = response['data'];
      final items = raw is List ? raw.whereType<Map>().map((m) => AdminMasterItem.fromJson(Map<String, dynamic>.from(m))).toList() : <AdminMasterItem>[];
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(error);
        _loading = false;
      });
    }
  }

  Future<void> _add() async {
    final name = await showNamePrompt(context, title: 'Add ${widget.singular}', message: '${widget.singular} name', maxLength: _maxLength);
    if (name == null) return;
    try {
      await widget.apiClient.post(widget.listPath, body: {'name': name}, authenticated: true);
      await _load();
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Master Data', message: friendlyErrorMessage(error));
    }
  }

  Future<void> _editOrToggle(AdminMasterItem item) async {
    final choice = await showRenameToggleSheet(context, itemName: item.name, isActive: item.isActive);
    if (choice == 'rename') {
      final name = await showNamePrompt(context, title: 'Edit ${widget.singular}', message: '${widget.singular} name', initialValue: item.name, maxLength: _maxLength);
      if (name == null) return;
      await _update(item.id, name, item.isActive);
    } else if (choice == 'toggle') {
      await _update(item.id, item.name, !item.isActive);
    }
  }

  Future<void> _update(int id, String name, bool active) async {
    try {
      await widget.apiClient.put('${widget.listPath}/$id', body: {'name': name, 'isActive': active}, authenticated: true);
      await _load();
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Master Data', message: friendlyErrorMessage(error));
      await _load();
    }
  }

  Future<void> _delete(AdminMasterItem item) => confirmAndDelete(
        context,
        title: 'Delete master data',
        message: 'Delete "${item.name}"? This cannot be undone. Records referenced elsewhere cannot be deleted.',
        actionLabel: 'Delete',
        successMessage: '“${item.name}” was deleted successfully.',
        delete: () => widget.apiClient.delete('${widget.listPath}/${item.id}', authenticated: true),
        reload: _load,
      );

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final visible = query.isEmpty ? _items : _items.where((i) => i.name.toLowerCase().contains(query)).toList();

    return RefreshIndicator(
      color: AppPalette.maroon,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 20),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          MasterDataSearchHeader(controller: _searchController, hint: widget.hint, onAdd: _add, addLabel: 'Add'),
          const SizedBox(height: 10),
          if (_loading && _items.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(color: AppPalette.maroon))),
          if (!_loading && _error != null)
            Padding(padding: const EdgeInsets.all(16), child: Column(children: [Text(_error!, style: const TextStyle(color: AppPalette.error)), TextButton(onPressed: _load, child: const Text('Retry'))])),
          if (!_loading && _error == null && visible.isEmpty)
            Padding(padding: const EdgeInsets.all(20), child: Text(query.isEmpty ? 'No ${widget.singular.toLowerCase()}s available.' : 'No matching ${widget.singular.toLowerCase()}s.', textAlign: TextAlign.center, style: const TextStyle(color: AppPalette.secondary))),
          ...visible.map((item) => MasterDataRow(
                key: ValueKey('${widget.listPath}-${item.id}'),
                name: item.name,
                isActive: item.isActive,
                onTap: () {},
                onToggleActive: (v) => _update(item.id, item.name, v),
                onEdit: () => _editOrToggle(item),
                onDelete: () => _delete(item),
              )),
        ],
      ),
    );
  }
}

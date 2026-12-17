import 'package:flutter/material.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../data/models/admin_master_item.dart';
import '../../widgets/master_data_helpers.dart';
import '../../../../../core/errors/friendly_error_message.dart';

/// Mirrors AdminCommunityPage.xaml.cs / AdminCommunityService
/// (AdminManagementServices.cs): Religion -> Caste -> SubCaste drill-down.
/// GET/POST/PUT/DELETE /reference-data/admin/religions,
/// /reference-data/admin/castes?religionId=, /reference-data/admin/sub-castes?casteId=.
/// Name max length 150. Add Caste/SubCaste requires a selected parent
/// (taken from the current drill context, not a picker in the dialog).
class CommunityMasterDataTab extends StatefulWidget {
  const CommunityMasterDataTab({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<CommunityMasterDataTab> createState() => _CommunityMasterDataTabState();
}

class _CommunityMasterDataTabState extends State<CommunityMasterDataTab> {
  static const _maxLength = 150;

  bool _loading = true;
  String? _error;
  List<AdminMasterItem> _religions = [];
  List<AdminMasterItem> _castes = [];
  List<AdminMasterItem> _subCastes = [];
  AdminMasterItem? _selectedReligion;
  AdminMasterItem? _selectedCaste;
  int _level = 0;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() {}));
    _loadReligions();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadReligions() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await widget.apiClient.get('/reference-data/admin/religions', authenticated: true);
      final items = _parse(response['data']);
      if (!mounted) return;
      setState(() {
        _religions = items;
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

  List<AdminMasterItem> _parse(dynamic raw) =>
      raw is List ? raw.whereType<Map>().map((m) => AdminMasterItem.fromJson(Map<String, dynamic>.from(m))).toList() : <AdminMasterItem>[];

  Future<void> _loadCastes(AdminMasterItem religion) async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final response = await widget.apiClient.get('/reference-data/admin/castes?religionId=${religion.id}', authenticated: true);
      if (!mounted) return;
      setState(() {
        _castes = _parse(response['data']);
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

  Future<void> _loadSubCastes(AdminMasterItem caste) async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final response = await widget.apiClient.get('/reference-data/admin/sub-castes?casteId=${caste.id}', authenticated: true);
      if (!mounted) return;
      setState(() {
        _subCastes = _parse(response['data']);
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

  void _selectReligion(AdminMasterItem religion) {
    _searchController.clear();
    setState(() {
      _selectedReligion = religion;
      _selectedCaste = null;
      _castes = [];
      _subCastes = [];
      _level = 1;
    });
    _loadCastes(religion);
  }

  void _selectCaste(AdminMasterItem caste) {
    _searchController.clear();
    setState(() {
      _selectedCaste = caste;
      _subCastes = [];
      _level = 2;
    });
    _loadSubCastes(caste);
  }

  void _backLevel() {
    _searchController.clear();
    setState(() {
      if (_level == 2) {
        _level = 1;
      } else if (_level == 1) {
        _level = 0;
        _selectedReligion = null;
      }
    });
  }

  Future<void> _addReligion() async {
    final name = await showNamePrompt(context, title: 'Add Religion', message: 'Religion name', maxLength: _maxLength);
    if (name == null) return;
    try {
      await widget.apiClient.post('/reference-data/admin/religions', body: {'name': name}, authenticated: true);
      await _loadReligions();
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Community', message: friendlyErrorMessage(error));
    }
  }

  Future<void> _addCaste() async {
    if (_selectedReligion == null) {
      await showSimpleAlert(context, title: 'Community', message: 'Select a religion first.');
      return;
    }
    final name = await showNamePrompt(context, title: 'Add Caste', message: 'Caste name', maxLength: _maxLength);
    if (name == null) return;
    try {
      await widget.apiClient.post('/reference-data/admin/castes', body: {'religionId': _selectedReligion!.id, 'name': name}, authenticated: true);
      await _loadCastes(_selectedReligion!);
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Community', message: friendlyErrorMessage(error));
    }
  }

  Future<void> _addSubCaste() async {
    if (_selectedCaste == null) {
      await showSimpleAlert(context, title: 'Community', message: 'Select a caste first.');
      return;
    }
    final name = await showNamePrompt(context, title: 'Add Sub-Caste', message: 'Sub-caste name', maxLength: _maxLength);
    if (name == null) return;
    try {
      await widget.apiClient.post('/reference-data/admin/sub-castes', body: {'casteId': _selectedCaste!.id, 'name': name}, authenticated: true);
      await _loadSubCastes(_selectedCaste!);
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Community', message: friendlyErrorMessage(error));
    }
  }

  Future<void> _editReligion(AdminMasterItem item) async {
    final choice = await showRenameToggleSheet(context, itemName: item.name, isActive: item.isActive);
    if (choice == 'rename') {
      final name = await showNamePrompt(context, title: 'Edit Religion', message: 'Religion name', initialValue: item.name, maxLength: _maxLength);
      if (name == null) return;
      await _putReligion(item.id, name, item.isActive);
    } else if (choice == 'toggle') {
      await _putReligion(item.id, item.name, !item.isActive);
    }
  }

  Future<void> _putReligion(int id, String name, bool active) async {
    try {
      await widget.apiClient.put('/reference-data/admin/religions/$id', body: {'name': name, 'isActive': active}, authenticated: true);
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Community', message: friendlyErrorMessage(error));
    } finally {
      await _loadReligions();
    }
  }

  Future<void> _editCaste(AdminMasterItem item) async {
    final choice = await showRenameToggleSheet(context, itemName: item.name, isActive: item.isActive);
    if (choice == 'rename') {
      final name = await showNamePrompt(context, title: 'Edit Caste', message: 'Caste name', initialValue: item.name, maxLength: _maxLength);
      if (name == null) return;
      await _putCaste(item.id, name, item.isActive);
    } else if (choice == 'toggle') {
      await _putCaste(item.id, item.name, !item.isActive);
    }
  }

  Future<void> _putCaste(int id, String name, bool active) async {
    try {
      await widget.apiClient.put('/reference-data/admin/castes/$id', body: {'name': name, 'isActive': active}, authenticated: true);
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Community', message: friendlyErrorMessage(error));
    } finally {
      if (_selectedReligion != null) await _loadCastes(_selectedReligion!);
    }
  }

  Future<void> _editSubCaste(AdminMasterItem item) async {
    final choice = await showRenameToggleSheet(context, itemName: item.name, isActive: item.isActive);
    if (choice == 'rename') {
      final name = await showNamePrompt(context, title: 'Edit Sub-Caste', message: 'Sub-caste name', initialValue: item.name, maxLength: _maxLength);
      if (name == null) return;
      await _putSubCaste(item.id, name, item.isActive);
    } else if (choice == 'toggle') {
      await _putSubCaste(item.id, item.name, !item.isActive);
    }
  }

  Future<void> _putSubCaste(int id, String name, bool active) async {
    try {
      await widget.apiClient.put('/reference-data/admin/sub-castes/$id', body: {'name': name, 'isActive': active}, authenticated: true);
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Community', message: friendlyErrorMessage(error));
    } finally {
      if (_selectedCaste != null) await _loadSubCastes(_selectedCaste!);
    }
  }

  Future<void> _deleteReligion(AdminMasterItem item) => confirmAndDelete(
        context,
        title: 'Delete master data',
        message: 'Delete "${item.name}"? This cannot be undone. Records referenced elsewhere cannot be deleted.',
        actionLabel: 'Delete',
        successMessage: '“${item.name}” was deleted successfully.',
        delete: () => widget.apiClient.delete('/reference-data/admin/religions/${item.id}', authenticated: true),
        reload: () {
          if (!mounted) return Future.value();
          if (_selectedReligion?.id == item.id) {
            setState(() {
              _selectedReligion = null;
              _level = 0;
            });
          }
          return _loadReligions();
        },
      );

  Future<void> _deleteCaste(AdminMasterItem item) => confirmAndDelete(
        context,
        title: 'Delete master data',
        message: 'Delete "${item.name}"? This cannot be undone. Records referenced elsewhere cannot be deleted.',
        actionLabel: 'Delete',
        successMessage: '“${item.name}” was deleted successfully.',
        delete: () => widget.apiClient.delete('/reference-data/admin/castes/${item.id}', authenticated: true),
        reload: () {
          if (!mounted) return Future.value();
          if (_selectedCaste?.id == item.id) {
            setState(() {
              _selectedCaste = null;
              _level = 1;
            });
          }
          return _selectedReligion == null ? Future.value() : _loadCastes(_selectedReligion!);
        },
      );

  Future<void> _deleteSubCaste(AdminMasterItem item) => confirmAndDelete(
        context,
        title: 'Delete master data',
        message: 'Delete "${item.name}"? This cannot be undone. Records referenced elsewhere cannot be deleted.',
        actionLabel: 'Delete',
        successMessage: '“${item.name}” was deleted successfully.',
        delete: () => widget.apiClient.delete('/reference-data/admin/sub-castes/${item.id}', authenticated: true),
        reload: () => _selectedCaste == null ? Future.value() : _loadSubCastes(_selectedCaste!),
      );

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    List<AdminMasterItem> source;
    String hint;
    String addLabel;
    VoidCallback onAdd;
    void Function(AdminMasterItem) onTap;
    void Function(AdminMasterItem) onEdit;
    void Function(AdminMasterItem) onDelete;

    switch (_level) {
      case 1:
        source = _castes;
        hint = 'Search castes…';
        addLabel = 'Caste';
        onAdd = _addCaste;
        onTap = _selectCaste;
        onEdit = _editCaste;
        onDelete = _deleteCaste;
        break;
      case 2:
        source = _subCastes;
        hint = 'Search sub-castes…';
        addLabel = 'Sub-Caste';
        onAdd = _addSubCaste;
        onTap = (_) {};
        onEdit = _editSubCaste;
        onDelete = _deleteSubCaste;
        break;
      default:
        source = _religions;
        hint = 'Search religions…';
        addLabel = 'Religion';
        onAdd = _addReligion;
        onTap = _selectReligion;
        onEdit = _editReligion;
        onDelete = _deleteReligion;
    }
    final visible = query.isEmpty ? source : source.where((i) => i.name.toLowerCase().contains(query)).toList();

    return Column(children: [
      if (_level > 0)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _backLevel,
            icon: const Icon(Icons.chevron_left, size: 18),
            label: Text(_level == 2 ? (_selectedReligion?.name ?? 'Religions') : 'Religions'),
          ),
        ),
      if (_level == 1) Text(_selectedReligion?.name ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      if (_level == 2) Text('${_selectedReligion?.name ?? ''} · ${_selectedCaste?.name ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      const SizedBox(height: 8),
      Expanded(
        child: RefreshIndicator(
          color: AppPalette.maroon,
          onRefresh: () => _level == 0
              ? _loadReligions()
              : _level == 1
                  ? (_selectedReligion == null ? Future.value() : _loadCastes(_selectedReligion!))
                  : (_selectedCaste == null ? Future.value() : _loadSubCastes(_selectedCaste!)),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 20),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              MasterDataSearchHeader(controller: _searchController, hint: hint, onAdd: onAdd, addLabel: addLabel),
              const SizedBox(height: 10),
              if (_loading && source.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(color: AppPalette.maroon))),
              if (!_loading && _error != null)
                Padding(padding: const EdgeInsets.all(16), child: Column(children: [Text(_error!, style: const TextStyle(color: AppPalette.error)), TextButton(
                  onPressed: () => _level == 0
                      ? _loadReligions()
                      : _level == 1
                          ? (_selectedReligion == null ? Future.value() : _loadCastes(_selectedReligion!))
                          : (_selectedCaste == null ? Future.value() : _loadSubCastes(_selectedCaste!)),
                  child: const Text('Retry'),
                )])),
              if (!_loading && _error == null && visible.isEmpty)
                const Padding(padding: EdgeInsets.all(20), child: Text('No matching records.', textAlign: TextAlign.center, style: TextStyle(color: AppPalette.secondary))),
              ...visible.map((item) => MasterDataRow(
                    key: ValueKey('community-$_level-${item.id}'),
                    name: item.name,
                    isActive: item.isActive,
                    isSelected: _level == 1 ? _selectedCaste?.id == item.id : false,
                    onTap: () => onTap(item),
                    onToggleActive: (v) => _level == 0
                        ? _putReligion(item.id, item.name, v)
                        : _level == 1
                            ? _putCaste(item.id, item.name, v)
                            : _putSubCaste(item.id, item.name, v),
                    onEdit: () => onEdit(item),
                    onDelete: () => onDelete(item),
                  )),
            ],
          ),
        ),
      ),
    ]);
  }
}

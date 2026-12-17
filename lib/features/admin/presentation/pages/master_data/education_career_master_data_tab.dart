import 'package:flutter/material.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../data/models/admin_master_item.dart';
import '../../widgets/master_data_helpers.dart';
import '../../../../../core/errors/friendly_error_message.dart';

/// Mirrors AdminEducationCareerPage.xaml.cs / AdminEducationCareerService
/// (AdminManagementServices.cs). Two independent sub-tabs:
///
/// Education: Qualifications (flat) -> Courses for the selected
/// qualification -> Specializations (EducationFields) scoped to the
/// selected course. Deleting a specialization from level 2 actually
/// *unlinks* it from the course (UnlinkSpecializationFromCourse) rather
/// than deleting the master record — different confirm text, action
/// label ("Remove") and success message, matching MAUI exactly.
///
/// Career: Work Types (Occupations) and Occupations (Professions) are
/// both independent flat lists shown together — selecting a Work Type
/// does NOT filter the Occupations list (confirmed in
/// AdminEducationCareerPage.xaml.cs's SelectOccupationAsync comment and
/// AdminEducationCareerService.Professions(), which ignores its
/// occupationId parameter). CreateProfession also always passes a null
/// occupationId.
class EducationCareerMasterDataTab extends StatefulWidget {
  const EducationCareerMasterDataTab({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<EducationCareerMasterDataTab> createState() => _EducationCareerMasterDataTabState();
}

class _EducationCareerMasterDataTabState extends State<EducationCareerMasterDataTab> with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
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
            dividerColor: Colors.transparent,
            indicatorSize: TabBarIndicatorSize.tab,
            indicator: BoxDecoration(color: AppPalette.darkMaroon, borderRadius: BorderRadius.circular(10)),
            labelColor: AppPalette.surface,
            unselectedLabelColor: AppPalette.secondary,
            labelStyle: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, fontWeight: FontWeight.w700),
            unselectedLabelStyle: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, fontWeight: FontWeight.w600),
            padding: const EdgeInsets.all(4),
            tabs: const [Tab(height: 40, text: 'Education'), Tab(height: 40, text: 'Career')],
          ),
        ),
      ),
      const SizedBox(height: 10),
      Expanded(
        child: TabBarView(
          controller: _tabController,
          children: [
            _EducationPanel(apiClient: widget.apiClient),
            _CareerPanel(apiClient: widget.apiClient),
          ],
        ),
      ),
    ]);
  }
}

const _maxLength = 200;

class _EducationPanel extends StatefulWidget {
  const _EducationPanel({required this.apiClient});
  final ApiClient apiClient;

  @override
  State<_EducationPanel> createState() => _EducationPanelState();
}

class _EducationPanelState extends State<_EducationPanel> {
  bool _loading = true;
  String? _error;
  List<AdminMasterItem> _qualifications = [];
  List<AdminMasterItem> _courses = [];
  List<AdminMasterItem> _fields = [];
  AdminMasterItem? _selectedQualification;
  AdminMasterItem? _selectedCourse;
  int _level = 0;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    _loadQualifications();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<AdminMasterItem> _parse(dynamic raw) =>
      raw is List ? raw.whereType<Map>().map((m) => AdminMasterItem.fromJson(Map<String, dynamic>.from(m))).toList() : <AdminMasterItem>[];

  Future<void> _loadQualifications() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await widget.apiClient.get('/reference-data/admin/qualifications', authenticated: true);
      if (!mounted) return;
      setState(() {
        _qualifications = _parse(response['data']);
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

  Future<void> _loadCourses(AdminMasterItem qualification) async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final response = await widget.apiClient.get('/reference-data/admin/courses?qualificationId=${qualification.id}', authenticated: true);
      if (!mounted) return;
      setState(() {
        _courses = _parse(response['data']);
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

  Future<void> _loadFields(AdminMasterItem course) async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final response = await widget.apiClient.get('/reference-data/admin/education-fields?courseId=${course.id}', authenticated: true);
      if (!mounted) return;
      setState(() {
        _fields = _parse(response['data']);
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

  void _selectQualification(AdminMasterItem item) {
    _search.clear();
    setState(() {
      _selectedQualification = item;
      _selectedCourse = null;
      _courses = [];
      _fields = [];
      _level = 1;
    });
    _loadCourses(item);
  }

  void _selectCourse(AdminMasterItem item) {
    _search.clear();
    setState(() {
      _selectedCourse = item;
      _fields = [];
      _level = 2;
    });
    _loadFields(item);
  }

  void _backLevel() {
    _search.clear();
    setState(() {
      if (_level == 2) {
        _level = 1;
      } else if (_level == 1) {
        _level = 0;
        _selectedQualification = null;
      }
    });
  }

  Future<void> _addQualification() async {
    final name = await showNamePrompt(context, title: 'Add Education Level', message: 'Education level name', maxLength: _maxLength);
    if (name == null) return;
    try {
      await widget.apiClient.post('/reference-data/admin/qualifications', body: {'name': name}, authenticated: true);
      await _loadQualifications();
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Education & Career', message: friendlyErrorMessage(error));
    }
  }

  Future<void> _addCourse() async {
    if (_selectedQualification == null) {
      await showSimpleAlert(context, title: 'Education & Career', message: 'Select an education level first.');
      return;
    }
    final name = await showNamePrompt(context, title: 'Add Course', message: 'Course / Degree name', maxLength: _maxLength);
    if (name == null) return;
    try {
      await widget.apiClient.post('/reference-data/admin/courses', body: {'qualificationId': _selectedQualification!.id, 'name': name}, authenticated: true);
      await _loadCourses(_selectedQualification!);
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Education & Career', message: friendlyErrorMessage(error));
    }
  }

  Future<void> _addField() async {
    if (_selectedCourse == null) {
      await showSimpleAlert(context, title: 'Education & Career', message: 'Select a course / degree first.');
      return;
    }
    final name = await showNamePrompt(context, title: 'Add Specialization', message: 'Specialization name', maxLength: _maxLength);
    if (name == null) return;
    try {
      await widget.apiClient.post('/reference-data/admin/education-fields', body: {'name': name, 'courseId': _selectedCourse!.id}, authenticated: true);
      await _loadFields(_selectedCourse!);
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Education & Career', message: friendlyErrorMessage(error));
    }
  }

  Future<void> _editQualification(AdminMasterItem item) async {
    final choice = await showRenameToggleSheet(context, itemName: item.name, isActive: item.isActive);
    if (choice == 'rename') {
      final name = await showNamePrompt(context, title: 'Edit Education Level', message: 'Education level name', initialValue: item.name, maxLength: _maxLength);
      if (name == null) return;
      await _putQualification(item.id, name, item.isActive);
    } else if (choice == 'toggle') {
      await _putQualification(item.id, item.name, !item.isActive);
    }
  }

  Future<void> _putQualification(int id, String name, bool active) async {
    try {
      await widget.apiClient.put('/reference-data/admin/qualifications/$id', body: {'name': name, 'isActive': active}, authenticated: true);
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Education & Career', message: friendlyErrorMessage(error));
    } finally {
      await _loadQualifications();
    }
  }

  Future<void> _editCourse(AdminMasterItem item) async {
    final choice = await showRenameToggleSheet(context, itemName: item.name, isActive: item.isActive);
    if (choice == 'rename') {
      final name = await showNamePrompt(context, title: 'Edit Course', message: 'Course name', initialValue: item.name, maxLength: _maxLength);
      if (name == null) return;
      await _putCourse(item.id, name, item.isActive);
    } else if (choice == 'toggle') {
      await _putCourse(item.id, item.name, !item.isActive);
    }
  }

  Future<void> _putCourse(int id, String name, bool active) async {
    try {
      await widget.apiClient.put('/reference-data/admin/courses/$id', body: {'name': name, 'isActive': active}, authenticated: true);
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Education & Career', message: friendlyErrorMessage(error));
    } finally {
      if (_selectedQualification != null) await _loadCourses(_selectedQualification!);
    }
  }

  Future<void> _editField(AdminMasterItem item) async {
    final choice = await showRenameToggleSheet(context, itemName: item.name, isActive: item.isActive);
    if (choice == 'rename') {
      final name = await showNamePrompt(context, title: 'Edit Specialization', message: 'Field name', initialValue: item.name, maxLength: _maxLength);
      if (name == null) return;
      await _putField(item.id, name, item.isActive);
    } else if (choice == 'toggle') {
      await _putField(item.id, item.name, !item.isActive);
    }
  }

  Future<void> _putField(int id, String name, bool active) async {
    try {
      await widget.apiClient.put('/reference-data/admin/education-fields/$id', body: {'name': name, 'isActive': active}, authenticated: true);
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Education & Career', message: friendlyErrorMessage(error));
    } finally {
      if (_selectedCourse != null) await _loadFields(_selectedCourse!);
    }
  }

  Future<void> _deleteQualification(AdminMasterItem item) => confirmAndDelete(
        context,
        title: 'Delete master data',
        message: 'Delete "${item.name}"? This cannot be undone. Records referenced elsewhere cannot be deleted.',
        actionLabel: 'Delete',
        successMessage: '“${item.name}” was deleted successfully.',
        delete: () => widget.apiClient.delete('/reference-data/admin/qualifications/${item.id}', authenticated: true),
        reload: _loadQualifications,
      );

  Future<void> _deleteCourse(AdminMasterItem item) => confirmAndDelete(
        context,
        title: 'Delete master data',
        message: 'Delete "${item.name}"? This cannot be undone. Records referenced elsewhere cannot be deleted.',
        actionLabel: 'Delete',
        successMessage: '“${item.name}” was deleted successfully.',
        delete: () => widget.apiClient.delete('/reference-data/admin/courses/${item.id}', authenticated: true),
        reload: () {
          if (!mounted) return Future.value();
          if (_selectedCourse?.id == item.id) {
            setState(() {
              _selectedCourse = null;
              _level = 1;
            });
          }
          return _selectedQualification == null ? Future.value() : _loadCourses(_selectedQualification!);
        },
      );

  // Removing a specialization from level 2 unlinks it from the course — it
  // does not delete the master record (matches UnlinkSpecializationFromCourse).
  Future<void> _removeField(AdminMasterItem item) {
    if (_selectedCourse == null) return Future.value();
    return confirmAndDelete(
      context,
      title: 'Remove specialization',
      message: 'Remove "${item.name}" from this course? The specialization master record and other course links will remain.',
      actionLabel: 'Remove',
      successMessage: '“${item.name}” was removed from this course.',
      delete: () => widget.apiClient.delete('/reference-data/admin/courses/${_selectedCourse!.id}/specializations/${item.id}', authenticated: true),
      reload: () => _loadFields(_selectedCourse!),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    List<AdminMasterItem> source;
    String hint;
    String addLabel;
    VoidCallback onAdd;
    void Function(AdminMasterItem) onTap;
    void Function(AdminMasterItem) onEdit;
    void Function(AdminMasterItem) onDelete;
    IconData deleteIcon = Icons.delete_outline;

    if (_level == 0) {
      source = _qualifications;
      hint = 'Search education levels…';
      addLabel = 'Level';
      onAdd = _addQualification;
      onTap = _selectQualification;
      onEdit = _editQualification;
      onDelete = _deleteQualification;
    } else if (_level == 1) {
      source = _courses;
      hint = 'Search courses…';
      addLabel = 'Course';
      onAdd = _addCourse;
      onTap = _selectCourse;
      onEdit = _editCourse;
      onDelete = _deleteCourse;
    } else {
      source = _fields;
      hint = 'Search specializations…';
      addLabel = 'Specialization';
      onAdd = _addField;
      onTap = (_) {};
      onEdit = _editField;
      onDelete = _removeField;
      deleteIcon = Icons.link_off;
    }
    final visible = query.isEmpty ? source : source.where((i) => i.name.toLowerCase().contains(query)).toList();

    return Column(children: [
      if (_level > 0)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(onPressed: _backLevel, icon: const Icon(Icons.chevron_left, size: 18), label: Text(_level == 2 ? (_selectedQualification?.name ?? 'Courses') : 'Education levels')),
        ),
      if (_level == 2) Text('${_selectedQualification?.name ?? ''} · ${_selectedCourse?.name ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      const SizedBox(height: 8),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 20),
          children: [
            MasterDataSearchHeader(controller: _search, hint: hint, onAdd: onAdd, addLabel: addLabel),
            const SizedBox(height: 10),
            if (_loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(color: AppPalette.maroon))),
            if (!_loading && _error != null)
              Padding(padding: const EdgeInsets.all(16), child: Column(children: [Text(_error!, style: const TextStyle(color: AppPalette.error)), TextButton(
                onPressed: () => _level == 0
                    ? _loadQualifications()
                    : _level == 1
                        ? (_selectedQualification == null ? Future.value() : _loadCourses(_selectedQualification!))
                        : (_selectedCourse == null ? Future.value() : _loadFields(_selectedCourse!)),
                child: const Text('Retry'),
              )])),
            if (!_loading && _error == null && visible.isEmpty)
              const Padding(padding: EdgeInsets.all(20), child: Text('No matching records.', textAlign: TextAlign.center, style: TextStyle(color: AppPalette.secondary))),
            ...visible.map((item) => MasterDataRow(
                  key: ValueKey('education-$_level-${item.id}'),
                  name: item.name,
                  isActive: item.isActive,
                  isSelected: _level == 0 ? _selectedQualification?.id == item.id : _level == 1 ? _selectedCourse?.id == item.id : false,
                  onTap: () => onTap(item),
                  onToggleActive: (v) => _level == 0
                      ? _putQualification(item.id, item.name, v)
                      : _level == 1
                          ? _putCourse(item.id, item.name, v)
                          : _putField(item.id, item.name, v),
                  onEdit: () => onEdit(item),
                  onDelete: () => onDelete(item),
                  deleteIcon: deleteIcon,
                )),
          ],
        ),
      ),
    ]);
  }
}

class _CareerPanel extends StatefulWidget {
  const _CareerPanel({required this.apiClient});
  final ApiClient apiClient;

  @override
  State<_CareerPanel> createState() => _CareerPanelState();
}

class _CareerPanelState extends State<_CareerPanel> {
  bool _loading = true;
  String? _error;
  List<AdminMasterItem> _occupations = []; // "Work Type"
  List<AdminMasterItem> _professions = []; // "Occupation / job title"
  final _occSearch = TextEditingController();
  final _profSearch = TextEditingController();

  @override
  void initState() {
    super.initState();
    _occSearch.addListener(() => setState(() {}));
    _profSearch.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _occSearch.dispose();
    _profSearch.dispose();
    super.dispose();
  }

  List<AdminMasterItem> _parse(dynamic raw) =>
      raw is List ? raw.whereType<Map>().map((m) => AdminMasterItem.fromJson(Map<String, dynamic>.from(m))).toList() : <AdminMasterItem>[];

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.apiClient.get('/reference-data/admin/occupations', authenticated: true),
        widget.apiClient.get('/reference-data/admin/professions', authenticated: true),
      ]);
      if (!mounted) return;
      setState(() {
        _occupations = _parse(results[0]['data']);
        _professions = _parse(results[1]['data']);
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

  Future<void> _reloadOccupations() async {
    final response = await widget.apiClient.get('/reference-data/admin/occupations', authenticated: true);
    if (!mounted) return;
    setState(() => _occupations = _parse(response['data']));
  }

  Future<void> _reloadProfessions() async {
    final response = await widget.apiClient.get('/reference-data/admin/professions', authenticated: true);
    if (!mounted) return;
    setState(() => _professions = _parse(response['data']));
  }

  Future<void> _addOccupation() async {
    final name = await showNamePrompt(context, title: 'Add Work Type', message: 'Work type name', maxLength: _maxLength);
    if (name == null) return;
    try {
      await widget.apiClient.post('/reference-data/admin/occupations', body: {'name': name}, authenticated: true);
      await _reloadOccupations();
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Education & Career', message: friendlyErrorMessage(error));
    }
  }

  Future<void> _addProfession() async {
    final name = await showNamePrompt(context, title: 'Add Occupation', message: 'Occupation / job title', maxLength: _maxLength);
    if (name == null) return;
    try {
      await widget.apiClient.post('/reference-data/admin/professions', body: {'occupationId': null, 'name': name}, authenticated: true);
      await _reloadProfessions();
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Education & Career', message: friendlyErrorMessage(error));
    }
  }

  Future<void> _editOccupation(AdminMasterItem item) async {
    final choice = await showRenameToggleSheet(context, itemName: item.name, isActive: item.isActive);
    if (choice == 'rename') {
      final name = await showNamePrompt(context, title: 'Edit Work Type', message: 'Work type name', initialValue: item.name, maxLength: _maxLength);
      if (name == null) return;
      await _putOccupation(item.id, name, item.isActive);
    } else if (choice == 'toggle') {
      await _putOccupation(item.id, item.name, !item.isActive);
    }
  }

  Future<void> _putOccupation(int id, String name, bool active) async {
    try {
      await widget.apiClient.put('/reference-data/admin/occupations/$id', body: {'name': name, 'isActive': active}, authenticated: true);
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Education & Career', message: friendlyErrorMessage(error));
    } finally {
      await _reloadOccupations();
    }
  }

  Future<void> _editProfession(AdminMasterItem item) async {
    final choice = await showRenameToggleSheet(context, itemName: item.name, isActive: item.isActive);
    if (choice == 'rename') {
      final name = await showNamePrompt(context, title: 'Edit Occupation', message: 'Occupation / job title', initialValue: item.name, maxLength: _maxLength);
      if (name == null) return;
      await _putProfession(item.id, name, item.isActive);
    } else if (choice == 'toggle') {
      await _putProfession(item.id, item.name, !item.isActive);
    }
  }

  Future<void> _putProfession(int id, String name, bool active) async {
    try {
      await widget.apiClient.put('/reference-data/admin/professions/$id', body: {'name': name, 'isActive': active}, authenticated: true);
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Education & Career', message: friendlyErrorMessage(error));
    } finally {
      await _reloadProfessions();
    }
  }

  Future<void> _deleteOccupation(AdminMasterItem item) => confirmAndDelete(
        context,
        title: 'Delete master data',
        message: 'Delete "${item.name}"? This cannot be undone. Records referenced elsewhere cannot be deleted.',
        actionLabel: 'Delete',
        successMessage: '“${item.name}” was deleted successfully.',
        delete: () => widget.apiClient.delete('/reference-data/admin/occupations/${item.id}', authenticated: true),
        reload: _reloadOccupations,
      );

  Future<void> _deleteProfession(AdminMasterItem item) => confirmAndDelete(
        context,
        title: 'Delete master data',
        message: 'Delete "${item.name}"? This cannot be undone. Records referenced elsewhere cannot be deleted.',
        actionLabel: 'Delete',
        successMessage: '“${item.name}” was deleted successfully.',
        delete: () => widget.apiClient.delete('/reference-data/admin/professions/${item.id}', authenticated: true),
        reload: _reloadProfessions,
      );

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator(color: AppPalette.maroon));
    if (_error != null) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(_error!, style: const TextStyle(color: AppPalette.error)), TextButton(onPressed: _load, child: const Text('Retry'))]));
    }
    final occQuery = _occSearch.text.trim().toLowerCase();
    final profQuery = _profSearch.text.trim().toLowerCase();
    final visibleOcc = occQuery.isEmpty ? _occupations : _occupations.where((o) => o.name.toLowerCase().contains(occQuery)).toList();
    final visibleProf = profQuery.isEmpty ? _professions : _professions.where((p) => p.name.toLowerCase().contains(profQuery)).toList();

    return RefreshIndicator(
      color: AppPalette.maroon,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 20),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const Text('Work types', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          const SizedBox(height: 6),
          MasterDataSearchHeader(controller: _occSearch, hint: 'Search work types…', onAdd: _addOccupation, addLabel: 'Work type'),
          const SizedBox(height: 6),
          ...visibleOcc.map((item) => MasterDataRow(
                key: ValueKey('occupation-${item.id}'),
                name: item.name,
                isActive: item.isActive,
                onTap: () => setState(() {}),
                onToggleActive: (v) => _putOccupation(item.id, item.name, v),
                onEdit: () => _editOccupation(item),
                onDelete: () => _deleteOccupation(item),
              )),
          const Divider(height: 24, color: AppPalette.border),
          const Text('Occupations', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          const SizedBox(height: 6),
          MasterDataSearchHeader(controller: _profSearch, hint: 'Search occupations…', onAdd: _addProfession, addLabel: 'Occupation'),
          const SizedBox(height: 6),
          ...visibleProf.map((item) => MasterDataRow(
                key: ValueKey('profession-${item.id}'),
                name: item.name,
                isActive: item.isActive,
                onTap: () => setState(() {}),
                onToggleActive: (v) => _putProfession(item.id, item.name, v),
                onEdit: () => _editProfession(item),
                onDelete: () => _deleteProfession(item),
              )),
        ],
      ),
    );
  }
}

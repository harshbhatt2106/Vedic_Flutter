import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../data/models/admin_master_item.dart';
import '../../widgets/master_data_helpers.dart';
import '../../../../../core/errors/friendly_error_message.dart';

/// Mirrors AdminLocationsPage.xaml.cs / AdminLocationService
/// (AdminManagementServices.cs): Country -> State -> City drill-down.
/// GET/POST/PUT/DELETE /locations/admin/countries, /states?countryId=,
/// /cities?stateId=&search= (city search is server-side; country/state
/// filtering is local). Name max length 100. Delete confirm text matches
/// MAUI's "Locations used by existing records cannot be deleted." wording
/// (distinct from the other Master Data tabs' generic wording).
class LocationsMasterDataTab extends StatefulWidget {
  const LocationsMasterDataTab({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<LocationsMasterDataTab> createState() => _LocationsMasterDataTabState();
}

class _LocationsMasterDataTabState extends State<LocationsMasterDataTab> {
  static const _maxLength = 100;

  bool _loading = true;
  String? _error;
  List<AdminCountryItem> _countries = [];
  List<AdminStateItem> _states = [];
  List<AdminCityItem> _cities = [];
  AdminCountryItem? _selectedCountry;
  AdminStateItem? _selectedState;
  int _level = 0; // 0 countries, 1 states, 2 cities
  final _searchController = TextEditingController();
  Timer? _citySearchDebounce;

  @override
  void initState() {
    super.initState();
    _loadCountries();
  }

  @override
  void dispose() {
    _citySearchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  List<T> _parse<T>(dynamic raw, T Function(Map<String, dynamic>) fromJson) =>
      raw is List ? raw.whereType<Map>().map((m) => fromJson(Map<String, dynamic>.from(m))).toList() : <T>[];

  Future<void> _loadCountries() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await widget.apiClient.get('/locations/admin/countries', authenticated: true);
      final items = _parse(response['data'], AdminCountryItem.fromJson)..sort((a, b) => a.countryName.compareTo(b.countryName));
      if (!mounted) return;
      setState(() {
        _countries = items;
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

  Future<void> _loadStates(AdminCountryItem country) async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final response = await widget.apiClient.get('/locations/admin/states?countryId=${country.countryId}', authenticated: true);
      final items = _parse(response['data'], AdminStateItem.fromJson)..sort((a, b) => a.stateName.compareTo(b.stateName));
      if (!mounted) return;
      setState(() {
        _states = items;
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

  int _cityRequestToken = 0;

  Future<void> _loadCities(AdminStateItem state, {String? search}) async {
    if (!mounted) return;
    final requestToken = ++_cityRequestToken;
    setState(() => _loading = true);
    try {
      final response = await widget.apiClient.get(
        '/locations/admin/cities?stateId=${state.stateId}&search=${Uri.encodeQueryComponent(search ?? '')}',
        authenticated: true,
      );
      final items = _parse(response['data'], AdminCityItem.fromJson);
      if (!mounted || requestToken != _cityRequestToken) return;
      setState(() {
        _cities = items;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || requestToken != _cityRequestToken) return;
      setState(() {
        _error = friendlyErrorMessage(error);
        _loading = false;
      });
    }
  }

  void _selectCountry(AdminCountryItem country) {
    _searchController.clear();
    setState(() {
      _selectedCountry = country;
      _selectedState = null;
      _states = [];
      _cities = [];
      _level = 1;
    });
    _loadStates(country);
  }

  void _selectState(AdminStateItem state) {
    _searchController.clear();
    setState(() {
      _selectedState = state;
      _cities = [];
      _level = 2;
    });
    _loadCities(state);
  }

  void _backLevel() {
    _searchController.clear();
    setState(() {
      if (_level == 2) {
        _level = 1;
      } else if (_level == 1) {
        _level = 0;
        _selectedCountry = null;
      }
    });
  }

  Future<void> _addCountry() async {
    final name = await showNamePrompt(context, title: 'Add Country', message: 'Country name', maxLength: _maxLength);
    if (name == null) return;
    try {
      await widget.apiClient.post('/locations/admin/countries', body: {'countryName': name}, authenticated: true);
      await _loadCountries();
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Locations', message: friendlyErrorMessage(error));
    }
  }

  Future<void> _addState() async {
    if (_selectedCountry == null) {
      await showSimpleAlert(context, title: 'Locations', message: 'Select a country before adding a state.');
      return;
    }
    final name = await showNamePrompt(context, title: 'Add State', message: 'State name', maxLength: _maxLength);
    if (name == null) return;
    try {
      await widget.apiClient.post('/locations/admin/states', body: {'countryId': _selectedCountry!.countryId, 'stateName': name}, authenticated: true);
      await _loadStates(_selectedCountry!);
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Locations', message: friendlyErrorMessage(error));
    }
  }

  Future<void> _addCity() async {
    if (_selectedState == null) {
      await showSimpleAlert(context, title: 'Locations', message: 'Select a country and state before adding a city.');
      return;
    }
    final name = await showNamePrompt(context, title: 'Add City', message: 'City name', maxLength: _maxLength);
    if (name == null) return;
    try {
      await widget.apiClient.post('/locations/admin/cities', body: {'stateId': _selectedState!.stateId, 'cityName': name}, authenticated: true);
      await _loadCities(_selectedState!);
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Locations', message: friendlyErrorMessage(error));
    }
  }

  Future<void> _editCountry(AdminCountryItem item) async {
    final choice = await showRenameToggleSheet(context, itemName: item.countryName, isActive: item.isActive);
    if (choice == 'rename') {
      final name = await showNamePrompt(context, title: 'Edit Country', message: 'Country name', initialValue: item.countryName, maxLength: _maxLength);
      if (name == null) return;
      await _putCountry(item.countryId, name, item.isActive);
    } else if (choice == 'toggle') {
      await _putCountry(item.countryId, item.countryName, !item.isActive);
    }
  }

  Future<void> _putCountry(int id, String name, bool active) async {
    try {
      await widget.apiClient.put('/locations/admin/countries/$id', body: {'countryName': name, 'isActive': active}, authenticated: true);
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Locations', message: friendlyErrorMessage(error));
    } finally {
      await _loadCountries();
    }
  }

  Future<void> _editState(AdminStateItem item) async {
    final choice = await showRenameToggleSheet(context, itemName: item.stateName, isActive: item.isActive);
    if (choice == 'rename') {
      final name = await showNamePrompt(context, title: 'Edit State', message: 'State name', initialValue: item.stateName, maxLength: _maxLength);
      if (name == null) return;
      await _putState(item.stateId, item.countryId, name, item.isActive);
    } else if (choice == 'toggle') {
      await _putState(item.stateId, item.countryId, item.stateName, !item.isActive);
    }
  }

  Future<void> _putState(int id, int countryId, String name, bool active) async {
    try {
      await widget.apiClient.put('/locations/admin/states/$id', body: {'countryId': countryId, 'stateName': name, 'isActive': active}, authenticated: true);
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Locations', message: friendlyErrorMessage(error));
    } finally {
      if (_selectedCountry != null) await _loadStates(_selectedCountry!);
    }
  }

  Future<void> _editCity(AdminCityItem item) async {
    final choice = await showRenameToggleSheet(context, itemName: item.cityName, isActive: item.isActive);
    if (choice == 'rename') {
      final name = await showNamePrompt(context, title: 'Edit City', message: 'City name', initialValue: item.cityName, maxLength: _maxLength);
      if (name == null) return;
      await _putCity(item.cityId, item.stateId, name, item.isActive);
    } else if (choice == 'toggle') {
      await _putCity(item.cityId, item.stateId, item.cityName, !item.isActive);
    }
  }

  Future<void> _putCity(int id, int stateId, String name, bool active) async {
    try {
      await widget.apiClient.put('/locations/admin/cities/$id', body: {'stateId': stateId, 'cityName': name, 'isActive': active}, authenticated: true);
    } catch (error) {
      if (mounted) await showSimpleAlert(context, title: 'Locations', message: friendlyErrorMessage(error));
    } finally {
      // _searchController would already be disposed if the tab was navigated
      // away from while the PUT above was in flight - reading .text on it
      // then throws, so this must bail before touching the controller at all.
      if (mounted && _selectedState != null) await _loadCities(_selectedState!, search: _searchController.text.trim());
    }
  }

  Future<void> _deleteCountry(AdminCountryItem item) => confirmAndDelete(
        context,
        title: 'Delete location',
        message: 'Delete "${item.countryName}"? This cannot be undone. Locations used by existing records cannot be deleted.',
        actionLabel: 'Delete',
        successMessage: '“${item.countryName}” was deleted successfully.',
        delete: () => widget.apiClient.delete('/locations/admin/countries/${item.countryId}', authenticated: true),
        reload: () {
          if (!mounted) return Future.value();
          if (_selectedCountry?.countryId == item.countryId) {
            setState(() {
              _selectedCountry = null;
              _level = 0;
            });
          }
          return _loadCountries();
        },
      );

  Future<void> _deleteState(AdminStateItem item) => confirmAndDelete(
        context,
        title: 'Delete location',
        message: 'Delete "${item.stateName}"? This cannot be undone. Locations used by existing records cannot be deleted.',
        actionLabel: 'Delete',
        successMessage: '“${item.stateName}” was deleted successfully.',
        delete: () => widget.apiClient.delete('/locations/admin/states/${item.stateId}', authenticated: true),
        reload: () {
          if (!mounted) return Future.value();
          if (_selectedState?.stateId == item.stateId) {
            setState(() {
              _selectedState = null;
              _level = 1;
            });
          }
          return _selectedCountry == null ? Future.value() : _loadStates(_selectedCountry!);
        },
      );

  Future<void> _deleteCity(AdminCityItem item) => confirmAndDelete(
        context,
        title: 'Delete location',
        message: 'Delete "${item.cityName}"? This cannot be undone. Locations used by existing records cannot be deleted.',
        actionLabel: 'Delete',
        successMessage: '“${item.cityName}” was deleted successfully.',
        delete: () => widget.apiClient.delete('/locations/admin/cities/${item.cityId}', authenticated: true),
        reload: () => (!mounted || _selectedState == null) ? Future.value() : _loadCities(_selectedState!, search: _searchController.text.trim()),
      );

  void _onCitySearchChanged() {
    _citySearchDebounce?.cancel();
    _citySearchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (_level == 2 && _selectedState != null) _loadCities(_selectedState!, search: _searchController.text.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();

    Widget rows;
    String hint;
    String addLabel;
    VoidCallback onAdd;
    final sourceEmpty = _level == 0 ? _countries.isEmpty : _level == 1 ? _states.isEmpty : _cities.isEmpty;

    if (_level == 0) {
      hint = 'Search countries…';
      addLabel = 'Country';
      onAdd = _addCountry;
      final visible = query.isEmpty ? _countries : _countries.where((c) => c.countryName.toLowerCase().contains(query)).toList();
      rows = Column(children: visible
          .map((item) => MasterDataRow(
                key: ValueKey('country-${item.countryId}'),
                name: item.countryName,
                isActive: item.isActive,
                isSelected: _selectedCountry?.countryId == item.countryId,
                onTap: () => _selectCountry(item),
                onToggleActive: (v) => _putCountry(item.countryId, item.countryName, v),
                onEdit: () => _editCountry(item),
                onDelete: () => _deleteCountry(item),
              ))
          .toList());
    } else if (_level == 1) {
      hint = 'Search states…';
      addLabel = 'State';
      onAdd = _addState;
      final visible = query.isEmpty ? _states : _states.where((s) => s.stateName.toLowerCase().contains(query)).toList();
      rows = Column(children: visible
          .map((item) => MasterDataRow(
                key: ValueKey('state-${item.stateId}'),
                name: item.stateName,
                isActive: item.isActive,
                isSelected: _selectedState?.stateId == item.stateId,
                onTap: () => _selectState(item),
                onToggleActive: (v) => _putState(item.stateId, item.countryId, item.stateName, v),
                onEdit: () => _editState(item),
                onDelete: () => _deleteState(item),
              ))
          .toList());
    } else {
      hint = 'Search cities…';
      addLabel = 'City';
      onAdd = _addCity;
      rows = Column(children: _cities
          .map((item) => MasterDataRow(
                key: ValueKey('city-${item.cityId}'),
                name: item.cityName,
                isActive: item.isActive,
                onTap: () {},
                onToggleActive: (v) => _putCity(item.cityId, item.stateId, item.cityName, v),
                onEdit: () => _editCity(item),
                onDelete: () => _deleteCity(item),
              ))
          .toList());
    }

    return Column(children: [
      if (_level > 0)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _backLevel,
            icon: const Icon(Icons.chevron_left, size: 18),
            label: Text(_level == 2 ? (_selectedCountry?.countryName ?? 'States') : 'Countries'),
          ),
        ),
      if (_level == 1) Text(_selectedCountry?.countryName ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      if (_level == 2) Text('${_selectedCountry?.countryName ?? ''} · ${_selectedState?.stateName ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      const SizedBox(height: 8),
      Expanded(
        child: RefreshIndicator(
          color: AppPalette.maroon,
          onRefresh: () => _level == 0
              ? _loadCountries()
              : _level == 1
                  ? (_selectedCountry == null ? Future.value() : _loadStates(_selectedCountry!))
                  : (_selectedState == null ? Future.value() : _loadCities(_selectedState!, search: _searchController.text.trim())),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 20),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              MasterDataSearchHeader(
                controller: _searchController,
                hint: hint,
                onAdd: onAdd,
                addLabel: addLabel,
                onChanged: (_) {
                  setState(() {});
                  if (_level == 2) _onCitySearchChanged();
                },
              ),
              const SizedBox(height: 10),
              if (_loading && sourceEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(color: AppPalette.maroon))),
              if (!_loading && _error != null)
                Padding(padding: const EdgeInsets.all(16), child: Column(children: [Text(_error!, style: const TextStyle(color: AppPalette.error)), TextButton(
                  onPressed: () => _level == 0
                      ? _loadCountries()
                      : _level == 1
                          ? (_selectedCountry == null ? Future.value() : _loadStates(_selectedCountry!))
                          : (_selectedState == null ? Future.value() : _loadCities(_selectedState!, search: _searchController.text.trim())),
                  child: const Text('Retry'),
                )])),
              if (_error == null) rows,
            ],
          ),
        ),
      ),
    ]);
  }
}

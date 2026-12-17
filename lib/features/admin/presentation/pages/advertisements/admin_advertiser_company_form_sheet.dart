import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../../../core/widgets/premium_select_field.dart';
import '../../../data/models/admin_mentor_models.dart';
import '../../../../../core/errors/friendly_error_message.dart';
import '../../../../../core/utils/unfocus_then_pop.dart';

enum _DurationType { days, monthly, yearly }

enum _LocationScope { all, country, state, city }

/// Mirrors AdvertisementsPage.tsx's Register/Edit Company modal
/// (POST/PUT /advertisements/admin/companies): on create, the campaign
/// (views allowed, duration, amount, location) is set up alongside the
/// company and a login is generated and texted to the owner; on edit, only
/// the four contact fields are editable, matching backend's
/// UpdateAdvertiserCompanyRequest shape.
class AdminAdvertiserCompanyFormSheet extends StatefulWidget {
  const AdminAdvertiserCompanyFormSheet({super.key, required this.apiClient, this.company});
  final ApiClient apiClient;
  final Map<String, dynamic>? company;

  @override
  State<AdminAdvertiserCompanyFormSheet> createState() => _AdminAdvertiserCompanyFormSheetState();
}

class _AdminAdvertiserCompanyFormSheetState extends State<AdminAdvertiserCompanyFormSheet> {
  late final TextEditingController _companyName;
  late final TextEditingController _ownerName;
  late final TextEditingController _mobile;
  late final TextEditingController _email;
  late final TextEditingController _viewsAllowed;
  late final TextEditingController _durationValue;
  late final TextEditingController _amount;

  _DurationType _durationType = _DurationType.days;
  _LocationScope _locationScope = _LocationScope.all;

  List<AdminLocationOption> _countries = [];
  List<AdminLocationOption> _states = [];
  List<AdminLocationOption> _cities = [];
  int? _countryId;
  int? _stateId;
  int? _cityId;
  bool _loadingCountries = true;
  bool _loadingStates = false;
  bool _loadingCities = false;
  bool _saving = false;
  String? _formError;
  int _stateRequestToken = 0;
  int _cityRequestToken = 0;

  bool get _editing => widget.company != null;

  @override
  void initState() {
    super.initState();
    _companyName = TextEditingController(text: widget.company?['companyName']?.toString() ?? '');
    _ownerName = TextEditingController(text: widget.company?['ownerName']?.toString() ?? '');
    _mobile = TextEditingController(text: widget.company?['mobileNumber']?.toString() ?? '');
    _email = TextEditingController(text: widget.company?['email']?.toString() ?? '');
    _viewsAllowed = TextEditingController();
    _durationValue = TextEditingController();
    _amount = TextEditingController();
    if (_editing) {
      _loadingCountries = false;
    } else {
      _loadCountries();
    }
  }

  @override
  void dispose() {
    _companyName.dispose();
    _ownerName.dispose();
    _mobile.dispose();
    _email.dispose();
    _viewsAllowed.dispose();
    _durationValue.dispose();
    _amount.dispose();
    super.dispose();
  }

  List<AdminLocationOption> _parseOptions(dynamic value) {
    if (value is! List) return [];
    return value.whereType<Map>().map((item) => AdminLocationOption.fromJson(Map<String, dynamic>.from(item))).toList();
  }

  Future<void> _loadCountries() async {
    try {
      final response = await widget.apiClient.get('/locations/countries', authenticated: true);
      if (!mounted) return;
      setState(() {
        _countries = _parseOptions(response['data']);
        _loadingCountries = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingCountries = false;
        _formError = friendlyErrorMessage(error);
      });
    }
  }

  Future<void> _onCountryChanged(int? value) async {
    final token = ++_stateRequestToken;
    ++_cityRequestToken;
    setState(() {
      _countryId = value;
      _stateId = null;
      _cityId = null;
      _states = [];
      _cities = [];
      _loadingStates = value != null;
      _formError = null;
    });
    if (value == null) return;
    try {
      final response = await widget.apiClient.get(
          '/locations/states?${Uri(queryParameters: {'countryId': '$value'}).query}',
          authenticated: true);
      if (!mounted || token != _stateRequestToken) return;
      setState(() {
        _states = _parseOptions(response['data']);
        _loadingStates = false;
      });
    } catch (error) {
      if (!mounted || token != _stateRequestToken) return;
      setState(() {
        _loadingStates = false;
        _formError = friendlyErrorMessage(error);
      });
    }
  }

  Future<void> _onStateChanged(int? value) async {
    final token = ++_cityRequestToken;
    setState(() {
      _stateId = value;
      _cityId = null;
      _cities = [];
      _loadingCities = value != null;
      _formError = null;
    });
    if (value == null) return;
    try {
      final response = await widget.apiClient
          .get('/locations/cities?${Uri(queryParameters: {'stateId': '$value'}).query}', authenticated: true);
      if (!mounted || token != _cityRequestToken) return;
      setState(() {
        _cities = _parseOptions(response['data']);
        _loadingCities = false;
      });
    } catch (error) {
      if (!mounted || token != _cityRequestToken) return;
      setState(() {
        _loadingCities = false;
        _formError = friendlyErrorMessage(error);
      });
    }
  }

  Future<void> _submit() async {
    if (_saving) return;
    final companyName = _companyName.text.trim();
    final ownerName = _ownerName.text.trim();
    final mobile = _mobile.text.replaceAll(RegExp(r'\D'), '');
    final email = _email.text.trim();

    if (companyName.isEmpty || ownerName.isEmpty || mobile.isEmpty || email.isEmpty) {
      setState(() => _formError = 'Please complete all required fields.');
      return;
    }
    if (mobile.length != 10) {
      setState(() => _formError = 'Enter a valid 10-digit mobile number.');
      return;
    }
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      setState(() => _formError = 'Enter a valid email address.');
      return;
    }

    Map<String, dynamic> body;
    if (_editing) {
      body = {
        'companyName': companyName,
        'ownerName': ownerName,
        'mobileNumber': mobile,
        'email': email,
      };
    } else {
      final viewsAllowed = int.tryParse(_viewsAllowed.text.trim());
      final durationValue = int.tryParse(_durationValue.text.trim());
      final amount = num.tryParse(_amount.text.trim());
      if (viewsAllowed == null || viewsAllowed < 1) {
        setState(() => _formError = 'Enter a valid number of views allowed.');
        return;
      }
      if (durationValue == null || durationValue < 1) {
        setState(() => _formError = 'Enter a valid duration value.');
        return;
      }
      if (amount == null || amount < 0) {
        setState(() => _formError = 'Enter a valid amount.');
        return;
      }
      if (_locationScope != _LocationScope.all && _countryId == null) {
        setState(() => _formError = 'Select a country.');
        return;
      }
      if ((_locationScope == _LocationScope.state || _locationScope == _LocationScope.city) &&
          _stateId == null) {
        setState(() => _formError = 'Select a state.');
        return;
      }
      if (_locationScope == _LocationScope.city && _cityId == null) {
        setState(() => _formError = 'Select a city.');
        return;
      }
      body = {
        'companyName': companyName,
        'ownerName': ownerName,
        'mobileNumber': mobile,
        'email': email,
        'viewsAllowed': viewsAllowed,
        'durationType': _durationType.index + 1,
        'durationValue': durationValue,
        'amount': amount,
        'locationScope': _locationScope.index + 1,
        'countryId': _locationScope == _LocationScope.all ? null : _countryId,
        'stateId': (_locationScope == _LocationScope.state || _locationScope == _LocationScope.city)
            ? _stateId
            : null,
        'cityId': _locationScope == _LocationScope.city ? _cityId : null,
      };
    }

    setState(() {
      _saving = true;
      _formError = null;
    });
    try {
      if (_editing) {
        await widget.apiClient.put(
          '/advertisements/admin/companies/${widget.company!['companyId']}',
          body: body,
          authenticated: true,
        );
      } else {
        await widget.apiClient.post(
          '/advertisements/admin/companies',
          body: body,
          authenticated: true,
        );
      }
      if (!mounted) return;
      unfocusThenPop(
        context,
        _editing
            ? 'Company details updated.'
            : 'Company registered. Login credentials have been texted to the owner.',
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _formError = friendlyErrorMessage(error);
        _saving = false;
      });
    }
  }

  Widget _locationDropdown({
    required String label,
    required int? value,
    required List<AdminLocationOption> options,
    required ValueChanged<int?>? onChanged,
    bool loading = false,
    String? disabledHint,
  }) {
    return PremiumSelectField<int>(
      label: '$label *',
      value: value,
      options: options.map((item) => PremiumSelectOption<int>(value: item.id, label: item.name)).toList(),
      onChanged: _saving || loading ? null : onChanged,
      enabled: !_saving && !loading && onChanged != null,
      loading: loading,
      hintText: disabledHint ?? 'Select $label',
      emptyText: 'No $label options are available.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: FractionallySizedBox(
        heightFactor: .94,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
          child: Column(children: [
            Center(
                child: Container(
                    width: 38,
                    height: 4,
                    decoration:
                        BoxDecoration(color: AppPalette.border, borderRadius: BorderRadius.circular(5)))),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                  child: Text(_editing ? 'Edit Company' : 'Register Company',
                      style: Theme.of(context).textTheme.titleLarge)),
              IconButton(
                  onPressed: _saving ? null : () => unfocusThenPop(context),
                  icon: const Icon(Icons.close)),
            ]),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _editing
                    ? "Update the company's basic contact details."
                    : "A login is generated automatically and texted to the owner's mobile number.",
                style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(children: [
                TextField(
                  controller: _companyName,
                  enabled: !_saving,
                  decoration:
                      const InputDecoration(labelText: 'Company Name *', prefixIcon: Icon(Icons.business_outlined)),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _ownerName,
                  enabled: !_saving,
                  textCapitalization: TextCapitalization.words,
                  decoration:
                      const InputDecoration(labelText: 'Owner Name *', prefixIcon: Icon(Icons.person_outline)),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _mobile,
                  enabled: !_saving,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                  decoration:
                      const InputDecoration(labelText: 'Mobile Number *', prefixIcon: Icon(Icons.phone_outlined)),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _email,
                  enabled: !_saving,
                  keyboardType: TextInputType.emailAddress,
                  textCapitalization: TextCapitalization.none,
                  decoration:
                      const InputDecoration(labelText: 'Email ID *', prefixIcon: Icon(Icons.email_outlined)),
                ),
                if (!_editing) ...[
                  const SizedBox(height: 18),
                  const Text('CAMPAIGN', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _viewsAllowed,
                    enabled: !_saving,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Number of Views Allowed *', hintText: 'e.g. 500'),
                  ),
                  const SizedBox(height: 10),
                  PremiumSelectField<_DurationType>(
                    label: 'Duration *',
                    value: _durationType,
                    options: const [
                      PremiumSelectOption(value: _DurationType.days, label: 'Days'),
                      PremiumSelectOption(value: _DurationType.monthly, label: 'Monthly'),
                      PremiumSelectOption(value: _DurationType.yearly, label: 'Yearly'),
                    ],
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _durationType = value ?? _DurationType.days),
                    enabled: !_saving,
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _durationValue,
                    enabled: !_saving,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: 'Duration Value *',
                      hintText: _durationType == _DurationType.days
                          ? 'Number of days'
                          : _durationType == _DurationType.monthly
                              ? 'Number of months'
                              : 'Number of years',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _amount,
                    enabled: !_saving,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
                    decoration: const InputDecoration(labelText: 'Amount (₹) *', hintText: 'e.g. 5000'),
                  ),
                  const SizedBox(height: 10),
                  PremiumSelectField<_LocationScope>(
                    label: 'Advertisement Location *',
                    value: _locationScope,
                    options: const [
                      PremiumSelectOption(value: _LocationScope.all, label: 'All Users'),
                      PremiumSelectOption(value: _LocationScope.country, label: 'Country'),
                      PremiumSelectOption(value: _LocationScope.state, label: 'State'),
                      PremiumSelectOption(value: _LocationScope.city, label: 'City'),
                    ],
                    onChanged: _saving
                        ? null
                        : (value) {
                            setState(() {
                              _locationScope = value ?? _LocationScope.all;
                              _countryId = null;
                              _stateId = null;
                              _cityId = null;
                              _states = [];
                              _cities = [];
                            });
                          },
                    enabled: !_saving,
                  ),
                  if (_locationScope != _LocationScope.all) ...[
                    const SizedBox(height: 10),
                    if (_loadingCountries)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Center(child: CircularProgressIndicator(color: AppPalette.maroon)),
                      )
                    else
                      _locationDropdown(
                          label: 'Country', value: _countryId, options: _countries, onChanged: _onCountryChanged),
                  ],
                  if (_locationScope == _LocationScope.state || _locationScope == _LocationScope.city) ...[
                    const SizedBox(height: 10),
                    _locationDropdown(
                      label: 'State',
                      value: _stateId,
                      options: _states,
                      onChanged: _countryId == null ? null : _onStateChanged,
                      loading: _loadingStates,
                      disabledHint: _countryId == null ? 'Select a country first' : 'Select state',
                    ),
                  ],
                  if (_locationScope == _LocationScope.city) ...[
                    const SizedBox(height: 10),
                    _locationDropdown(
                      label: 'City',
                      value: _cityId,
                      options: _cities,
                      onChanged: _stateId == null
                          ? null
                          : (value) => setState(() {
                                _cityId = value;
                                _formError = null;
                              }),
                      loading: _loadingCities,
                      disabledHint: _stateId == null ? 'Select a state first' : 'Select city',
                    ),
                  ],
                ],
                if (_formError != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        color: AppPalette.error.withValues(alpha: .07), borderRadius: BorderRadius.circular(12)),
                    child: Text(_formError!,
                        style: const TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.error)),
                  ),
                ],
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(
                      child: OutlinedButton(
                          onPressed: _saving ? null : () => unfocusThenPop(context),
                          child: const Text('Cancel'))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _saving ? null : _submit,
                      child: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: AppPalette.champagne))
                          : Text(_editing ? 'Save Changes' : 'Register Company'),
                    ),
                  ),
                ]),
                const SizedBox(height: 18),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

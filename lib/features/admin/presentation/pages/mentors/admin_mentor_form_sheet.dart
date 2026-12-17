import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../../../core/widgets/premium_select_field.dart';
import '../../../data/models/admin_member.dart';
import '../../../data/models/admin_mentor_models.dart';
import '../../../../../core/errors/friendly_error_message.dart';
import '../../../../../core/utils/unfocus_then_pop.dart';

/// Mirrors AdminMentorsPage.xaml.cs's EditAsync (AdminMentorsPage.xaml.cs) +
/// AdminMentorService.CreateAsync/UpdateAsync (AdminManagementServices.cs).
///
/// Key MAUI rules preserved exactly:
/// - Country/State/City are REQUIRED on both create AND edit — editing a
///   mentor without reselecting all three is rejected ("Changing a parent
///   location requires selecting its child locations again.").
/// - A profile photo (optional, JPG/PNG/WEBP, max 5MB) can only be attached
///   on CREATE — the edit form has no photo control in MAUI.
/// - First/last name max length 80 (not 100); email max length 254.
/// - Edit sends the mentor's current IsActive unchanged — toggling active
///   status is a separate action, not part of this form.
class AdminMentorFormSheet extends StatefulWidget {
  const AdminMentorFormSheet({super.key, required this.apiClient, this.mentor});
  final ApiClient apiClient;
  final AdminMember? mentor;

  @override
  State<AdminMentorFormSheet> createState() => _AdminMentorFormSheetState();
}

class _AdminMentorFormSheetState extends State<AdminMentorFormSheet> {
  late final TextEditingController _firstName;
  late final TextEditingController _lastName;
  late final TextEditingController _mobile;
  late final TextEditingController _email;
  List<AdminLocationOption> _countries = [];
  List<AdminLocationOption> _states = [];
  List<AdminLocationOption> _cities = [];
  int? _countryId;
  int? _stateId;
  int? _cityId;
  bool _loadingLocations = true;
  bool _loadingStates = false;
  bool _loadingCities = false;
  bool _saving = false;
  String? _formError;
  int _stateRequestToken = 0;
  int _cityRequestToken = 0;

  XFile? _selectedPhoto;
  Uint8List? _selectedPhotoBytes;

  bool get _editing => widget.mentor != null;

  @override
  void initState() {
    super.initState();
    _firstName = TextEditingController(text: widget.mentor?.firstName ?? '');
    _lastName = TextEditingController(text: widget.mentor?.lastName ?? '');
    _mobile = TextEditingController(text: widget.mentor?.mobileNumber ?? '');
    _email = TextEditingController(text: widget.mentor?.email ?? '');
    _loadLocations();
  }

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _mobile.dispose();
    _email.dispose();
    super.dispose();
  }

  List<AdminLocationOption> _parseOptions(dynamic value) {
    if (value is! List) return [];
    return value.whereType<Map>().map((item) => AdminLocationOption.fromJson(Map<String, dynamic>.from(item))).toList();
  }

  Future<List<AdminLocationOption>> _getStates(int countryId) async {
    final response = await widget.apiClient.get('/locations/states?${Uri(queryParameters: {'countryId': '$countryId'}).query}', authenticated: true);
    return _parseOptions(response['data']);
  }

  Future<List<AdminLocationOption>> _getCities(int stateId) async {
    final response = await widget.apiClient.get('/locations/cities?${Uri(queryParameters: {'stateId': '$stateId'}).query}', authenticated: true);
    return _parseOptions(response['data']);
  }

  Future<void> _loadLocations() async {
    try {
      final countriesResponse = await widget.apiClient.get('/locations/countries', authenticated: true);
      final countries = _parseOptions(countriesResponse['data']);
      var states = <AdminLocationOption>[];
      var cities = <AdminLocationOption>[];
      int? countryId;
      int? stateId;
      int? cityId;

      if (_editing) {
        try {
          final locationResponse = await widget.apiClient.get('/admin/mentors/${widget.mentor!.userId}/location', authenticated: true);
          final raw = locationResponse['data'];
          if (raw is Map) {
            final location = AdminMentorLocation.fromJson(Map<String, dynamic>.from(raw));
            countryId = location.countryId;
            stateId = location.stateId;
            cityId = location.cityId;
            if (countryId != null) states = await _getStates(countryId);
            if (stateId != null) cities = await _getCities(stateId);
          }
        } catch (_) {
          // Existing location fetch failure is not fatal; the fields stay empty
          // and the user must reselect them (same as MAUI's try/catch around
          // GetLocationAsync swallowing the error).
        }
      }

      if (!mounted) return;
      setState(() {
        _countries = countries;
        _states = states;
        _cities = cities;
        _countryId = countries.any((item) => item.id == countryId) ? countryId : null;
        _stateId = states.any((item) => item.id == stateId) ? stateId : null;
        _cityId = cities.any((item) => item.id == cityId) ? cityId : null;
        _loadingLocations = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingLocations = false;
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
      _loadingCities = false;
      _formError = null;
    });
    if (value == null) return;
    try {
      final states = await _getStates(value);
      if (!mounted || token != _stateRequestToken) return;
      setState(() {
        _states = states;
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
      final cities = await _getCities(value);
      if (!mounted || token != _cityRequestToken) return;
      setState(() {
        _cities = cities;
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

  Future<void> _pickPhoto() async {
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) {
        setState(() => _formError = 'Photo size cannot exceed 5 MB.');
        return;
      }
      if (bytes.isEmpty) {
        setState(() => _formError = 'The selected photo is empty. Choose another image.');
        return;
      }
      final extension = picked.name.split('.').last.toLowerCase();
      if (!['jpg', 'jpeg', 'png', 'webp'].contains(extension)) {
        setState(() => _formError = 'Choose a JPG, PNG, or WEBP image.');
        return;
      }
      setState(() {
        _selectedPhoto = picked;
        _selectedPhotoBytes = bytes;
        _formError = null;
      });
    } catch (error) {
      setState(() => _formError = friendlyErrorMessage(error));
    }
  }

  Future<void> _submit() async {
    if (_saving) return;
    final firstName = _firstName.text.trim();
    final lastName = _lastName.text.trim();
    // MAUI strips non-digit characters from the mobile field before validating.
    final mobile = _mobile.text.replaceAll(RegExp(r'\D'), '');
    final email = _email.text.trim();

    if (firstName.isEmpty || lastName.isEmpty || mobile.isEmpty || email.isEmpty) {
      setState(() => _formError = 'Please complete all required fields.');
      return;
    }
    if (mobile.length < 7 || mobile.length > 15) {
      setState(() => _formError = 'Enter a valid mobile number with 7 to 15 digits.');
      return;
    }
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      setState(() => _formError = 'Enter a valid email address.');
      return;
    }
    // Location is required on BOTH create and edit — matches MAUI exactly.
    if (_countryId == null || _stateId == null || _cityId == null) {
      setState(() => _formError = _editing
          ? 'Please select a country, state, and city. Changing a parent location requires selecting its child locations again.'
          : 'Please select a country, state, and city.');
      return;
    }

    setState(() {
      _saving = true;
      _formError = null;
    });
    try {
      Map<String, dynamic> response;
      if (_editing) {
        response = await widget.apiClient.put(
          '/admin/mentors/${widget.mentor!.userId}',
          body: {
            'firstName': firstName,
            'lastName': lastName,
            'mobileNumber': mobile,
            'email': email,
            'isActive': widget.mentor!.isActive,
            'countryId': _countryId,
            'stateId': _stateId,
            'cityId': _cityId,
          },
          authenticated: true,
        );
      } else {
        response = await widget.apiClient.postMultipartWithOptionalFile(
          '/admin/mentors',
          fields: {
            'FirstName': firstName,
            'LastName': lastName,
            'MobileNumber': mobile,
            'Email': email,
            'CountryId': _countryId.toString(),
            'StateId': _stateId.toString(),
            'CityId': _cityId.toString(),
          },
          bytes: _selectedPhotoBytes,
          filename: _selectedPhoto?.name,
          fieldName: 'Photo',
          authenticated: true,
        );
      }
      if (response['success'] == false) {
        throw Exception(response['message']?.toString() ?? 'Unable to save mentor. Please try again.');
      }
      if (!mounted) return;
      final serverMessage = response['message']?.toString();
      final fallback = _editing ? 'Mentor details updated.' : 'Mentor created.';
      unfocusThenPop(context, serverMessage == null || serverMessage.trim().isEmpty ? fallback : serverMessage);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _formError = friendlyErrorMessage(error).replaceFirst('Exception: ', '');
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
            Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: AppPalette.border, borderRadius: BorderRadius.circular(5)))),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: Text(_editing ? 'Edit Mentor' : 'Add Mentor', style: Theme.of(context).textTheme.titleLarge)),
              IconButton(onPressed: _saving ? null : () {
                unfocusThenPop(context);
              }, icon: const Icon(Icons.close)),
            ]),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _editing ? 'Updating details for ${widget.mentor!.displayName}.' : "Enter the mentor's account details. Credentials are generated securely.",
                style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(children: [
                TextField(
                  controller: _firstName,
                  enabled: !_saving,
                  textCapitalization: TextCapitalization.words,
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r"[a-zA-ZÀ-ÿ\s'.-]")), LengthLimitingTextInputFormatter(80)],
                  decoration: const InputDecoration(labelText: 'First Name *', prefixIcon: Icon(Icons.person_outline)),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _lastName,
                  enabled: !_saving,
                  textCapitalization: TextCapitalization.words,
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r"[a-zA-ZÀ-ÿ\s'.-]")), LengthLimitingTextInputFormatter(80)],
                  decoration: const InputDecoration(labelText: 'Last Name *', prefixIcon: Icon(Icons.person_outline)),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _mobile,
                  enabled: !_saving,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(15)],
                  decoration: const InputDecoration(labelText: 'Mobile Number *', prefixIcon: Icon(Icons.phone_outlined)),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _email,
                  enabled: !_saving,
                  keyboardType: TextInputType.emailAddress,
                  textCapitalization: TextCapitalization.none,
                  inputFormatters: [LengthLimitingTextInputFormatter(254)],
                  decoration: const InputDecoration(labelText: 'Email Address *', prefixIcon: Icon(Icons.email_outlined)),
                ),
                const SizedBox(height: 18),
                const Text('LOCATION', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                const SizedBox(height: 8),
                if (_loadingLocations)
                  const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Center(child: CircularProgressIndicator(color: AppPalette.maroon)))
                else ...[
                  _locationDropdown(label: 'Country', value: _countryId, options: _countries, onChanged: _onCountryChanged),
                  const SizedBox(height: 10),
                  _locationDropdown(
                    label: 'State',
                    value: _stateId,
                    options: _states,
                    onChanged: _countryId == null ? null : _onStateChanged,
                    loading: _loadingStates,
                    disabledHint: _countryId == null ? 'Select a country first' : 'Select state',
                  ),
                  const SizedBox(height: 10),
                  _locationDropdown(
                    label: 'City',
                    value: _cityId,
                    options: _cities,
                    onChanged: _stateId == null ? null : (value) => setState(() { _cityId = value; _formError = null; }),
                    loading: _loadingCities,
                    disabledHint: _stateId == null ? 'Select a state first' : 'Select city',
                  ),
                ],
                if (!_editing) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: const Color(0xFFFBF3E8), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFEAD9BD))),
                    child: const Text(
                      "A secure temporary password will be generated and sent to the mentor's email.",
                      style: TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: Color(0xFF6C513B)),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text('PROFILE PHOTO (OPTIONAL)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  const SizedBox(height: 8),
                  Text(_selectedPhoto?.name ?? 'No photo selected', style: const TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.secondary)),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(onPressed: _saving ? null : _pickPhoto, icon: const Icon(Icons.image_outlined), label: const Text('Choose profile photo')),
                ],
                if (_formError != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: AppPalette.error.withValues(alpha: .07), borderRadius: BorderRadius.circular(12)),
                    child: Text(_formError!, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.error)),
                  ),
                ],
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(child: OutlinedButton(onPressed: _saving ? null : () => unfocusThenPop(context), child: const Text('Cancel'))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _saving ? null : _submit,
                      child: _saving
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppPalette.champagne))
                          : Text(_editing ? 'Save Changes' : 'Create Mentor'),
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

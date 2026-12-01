/// Mirrors VedicVivah_APP.Services.AdminAppSettings (AdminManagementModels.cs).
class AdminAppSettings {
  final List<String> defaultMentorUserIds;
  final int maleOlderYears;
  final int maleYoungerYears;
  final int femaleOlderYears;
  final int femaleYoungerYears;
  final bool ageGapEnabled;

  AdminAppSettings({
    required this.defaultMentorUserIds,
    required this.maleOlderYears,
    required this.maleYoungerYears,
    required this.femaleOlderYears,
    required this.femaleYoungerYears,
    required this.ageGapEnabled,
  });

  factory AdminAppSettings.fromJson(Map<String, dynamic> json) {
    final listIds = json['defaultMentorUserIds'];
    final ids = listIds is List
        ? listIds.map((e) => e.toString()).toList()
        : (json['defaultMentorUserId']?.toString().isNotEmpty == true ? [json['defaultMentorUserId'].toString()] : <String>[]);

    int parseYears(dynamic value) {
      final parsed = int.tryParse(value?.toString() ?? '');
      return parsed == null ? 1 : (parsed < 1 ? 1 : parsed);
    }

    return AdminAppSettings(
      defaultMentorUserIds: ids,
      maleOlderYears: parseYears(json['discoverAgeGapMaleOlderYears']),
      maleYoungerYears: parseYears(json['discoverAgeGapMaleYoungerYears']),
      femaleOlderYears: parseYears(json['discoverAgeGapFemaleOlderYears']),
      femaleYoungerYears: parseYears(json['discoverAgeGapFemaleYoungerYears']),
      ageGapEnabled: json['discoverAgeGapEnabled'] != false,
    );
  }
}

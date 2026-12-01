/// Mirrors ReligionItem/CasteItem/SubCasteItem/EduCareerItem/EduCareerChildItem
/// (AdminManagementModels.cs) — all reduce to {id, name, isActive}, with
/// Caste/SubCaste/EduCareerChildItem additionally carrying a parentId.
class AdminMasterItem {
  final int id;
  final String name;
  final bool isActive;
  final int? parentId;

  AdminMasterItem({required this.id, required this.name, required this.isActive, this.parentId});

  factory AdminMasterItem.fromJson(Map<String, dynamic> json) => AdminMasterItem(
        id: (json['id'] as num?)?.toInt() ?? 0,
        name: json['name']?.toString() ?? '',
        isActive: json['isActive'] == true,
        parentId: (json['parentId'] as num?)?.toInt(),
      );
}

/// Mirrors CountryItem (AdminManagementModels.cs).
class AdminCountryItem {
  final int countryId;
  final String countryName;
  final bool isActive;
  AdminCountryItem({required this.countryId, required this.countryName, required this.isActive});

  factory AdminCountryItem.fromJson(Map<String, dynamic> json) => AdminCountryItem(
        countryId: (json['countryId'] as num?)?.toInt() ?? 0,
        countryName: json['countryName']?.toString() ?? '',
        isActive: json['isActive'] == true,
      );
}

/// Mirrors StateItem (AdminManagementModels.cs).
class AdminStateItem {
  final int stateId;
  final int countryId;
  final String stateName;
  final bool isActive;
  AdminStateItem({required this.stateId, required this.countryId, required this.stateName, required this.isActive});

  factory AdminStateItem.fromJson(Map<String, dynamic> json) => AdminStateItem(
        stateId: (json['stateId'] as num?)?.toInt() ?? 0,
        countryId: (json['countryId'] as num?)?.toInt() ?? 0,
        stateName: json['stateName']?.toString() ?? '',
        isActive: json['isActive'] == true,
      );
}

/// Mirrors CityItem (AdminManagementModels.cs).
class AdminCityItem {
  final int cityId;
  final int stateId;
  final String cityName;
  final bool isActive;
  AdminCityItem({required this.cityId, required this.stateId, required this.cityName, required this.isActive});

  factory AdminCityItem.fromJson(Map<String, dynamic> json) => AdminCityItem(
        cityId: (json['cityId'] as num?)?.toInt() ?? 0,
        stateId: (json['stateId'] as num?)?.toInt() ?? 0,
        cityName: json['cityName']?.toString() ?? '',
        isActive: json['isActive'] == true,
      );
}

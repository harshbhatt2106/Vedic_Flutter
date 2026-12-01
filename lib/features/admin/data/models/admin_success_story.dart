/// Mirrors VedicVivah_APP.Services.SuccessStory (AdminManagementModels.cs).
class AdminSuccessStory {
  final String id;
  final String husbandName;
  final String wifeName;
  final String marriedOn;
  final String message;
  final bool isPublished;
  final DateTime? createdAtUtc;
  final String? husbandUserId;
  final String? wifeUserId;

  AdminSuccessStory({
    required this.id,
    required this.husbandName,
    required this.wifeName,
    required this.marriedOn,
    required this.message,
    required this.isPublished,
    this.createdAtUtc,
    this.husbandUserId,
    this.wifeUserId,
  });

  factory AdminSuccessStory.fromJson(Map<String, dynamic> json) => AdminSuccessStory(
        id: json['id']?.toString() ?? '',
        husbandName: json['husbandName']?.toString() ?? '',
        wifeName: json['wifeName']?.toString() ?? '',
        marriedOn: json['marriedOn']?.toString() ?? '',
        message: json['message']?.toString() ?? '',
        isPublished: json['isPublished'] == true,
        createdAtUtc: DateTime.tryParse(json['createdAtUtc']?.toString() ?? ''),
        husbandUserId: json['husbandUserId']?.toString(),
        wifeUserId: json['wifeUserId']?.toString(),
      );
}

/// A member search result used only to pre-fill the husband/wife name fields
/// and optionally link a user ID — mirrors AdminUserItem's fields that
/// AdminSuccessStoriesPage.xaml.cs's MemberLabel/filter actually use.
class AdminStoryMemberOption {
  final String userId;
  final String firstName;
  final String? lastName;
  final String? gender;
  final String mobileNumber;

  AdminStoryMemberOption({required this.userId, required this.firstName, this.lastName, this.gender, required this.mobileNumber});

  factory AdminStoryMemberOption.fromJson(Map<String, dynamic> json) => AdminStoryMemberOption(
        userId: json['userId']?.toString() ?? '',
        firstName: json['firstName']?.toString() ?? '',
        lastName: json['lastName']?.toString(),
        gender: json['gender']?.toString(),
        mobileNumber: json['mobileNumber']?.toString() ?? '',
      );

  String get label {
    final name = [firstName, lastName].where((v) => v != null && v.trim().isNotEmpty).join(' ');
    return name.isEmpty ? userId : name;
  }
}

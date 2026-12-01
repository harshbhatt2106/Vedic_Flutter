/// Mirrors VedicVivah_APP.Services.AdminPrivacyPolicy (PrivacyPolicyService.cs).
class AdminPrivacyPolicy {
  final String id;
  final String title;
  final String details;
  final DateTime? createdAtUtc;
  final DateTime? updatedAtUtc;
  final DateTime? publishedAtUtc;
  final bool isPublished;

  AdminPrivacyPolicy({
    required this.id,
    required this.title,
    required this.details,
    this.createdAtUtc,
    this.updatedAtUtc,
    this.publishedAtUtc,
    required this.isPublished,
  });

  factory AdminPrivacyPolicy.fromJson(Map<String, dynamic> json) => AdminPrivacyPolicy(
        id: json['id']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        details: json['details']?.toString() ?? '',
        createdAtUtc: DateTime.tryParse(json['createdAtUtc']?.toString() ?? ''),
        updatedAtUtc: DateTime.tryParse(json['updatedAtUtc']?.toString() ?? ''),
        publishedAtUtc: DateTime.tryParse(json['publishedAtUtc']?.toString() ?? ''),
        isPublished: json['isPublished'] == true,
      );
}

/// Mirrors VedicVivah_APP.Services.AdminSupportTicket (AdminManagementModels.cs).
class AdminSupportTicket {
  final String id;
  final String userId;
  final String message;
  final String? adminReply;
  final String status;
  final String? category;
  final DateTime? createdAtUtc;
  final DateTime? repliedAtUtc;
  final String? userFirstName;
  final String? userLastName;
  final String? userMobile;

  AdminSupportTicket({
    required this.id,
    required this.userId,
    required this.message,
    this.adminReply,
    required this.status,
    this.category,
    this.createdAtUtc,
    this.repliedAtUtc,
    this.userFirstName,
    this.userLastName,
    this.userMobile,
  });

  factory AdminSupportTicket.fromJson(Map<String, dynamic> json) => AdminSupportTicket(
        id: json['id']?.toString() ?? '',
        userId: json['userId']?.toString() ?? '',
        message: json['message']?.toString() ?? '',
        adminReply: json['adminReply']?.toString(),
        status: json['status']?.toString() ?? 'Open',
        category: json['category']?.toString(),
        createdAtUtc: DateTime.tryParse(json['createdAtUtc']?.toString() ?? ''),
        repliedAtUtc: DateTime.tryParse(json['repliedAtUtc']?.toString() ?? ''),
        userFirstName: json['userFirstName']?.toString(),
        userLastName: json['userLastName']?.toString(),
        userMobile: json['userMobile']?.toString(),
      );

  String get userName {
    final name = [userFirstName, userLastName].where((v) => v != null && v.trim().isNotEmpty).join(' ');
    return name.isEmpty ? 'Unknown User' : name;
  }
}

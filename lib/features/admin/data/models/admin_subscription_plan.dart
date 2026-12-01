/// Mirrors VedicVivah_APP.Services.SubscriptionPlanDto / SubscriptionStatsDto
/// (SubscriptionPlansService.cs).
class AdminSubscriptionPlan {
  final String id;
  final String name;
  final String shortDescription;
  final String? description;
  final double price;
  final int durationMonths;
  final List<String> features;
  final bool isActive;
  final bool isFeatured;
  final int displayOrder;
  final int subscriberCount;
  final DateTime? createdAtUtc;

  AdminSubscriptionPlan({
    required this.id,
    required this.name,
    required this.shortDescription,
    this.description,
    required this.price,
    required this.durationMonths,
    required this.features,
    required this.isActive,
    required this.isFeatured,
    required this.displayOrder,
    required this.subscriberCount,
    this.createdAtUtc,
  });

  factory AdminSubscriptionPlan.fromJson(Map<String, dynamic> json) => AdminSubscriptionPlan(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        shortDescription: json['shortDescription']?.toString() ?? '',
        description: json['description']?.toString(),
        price: (json['price'] as num?)?.toDouble() ?? 0,
        durationMonths: (json['durationMonths'] as num?)?.toInt() ?? 0,
        features: json['features'] is List ? List<String>.from((json['features'] as List).map((e) => e.toString())) : const [],
        isActive: json['isActive'] == true,
        isFeatured: json['isFeatured'] == true,
        displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
        subscriberCount: (json['subscriberCount'] as num?)?.toInt() ?? 0,
        createdAtUtc: DateTime.tryParse(json['createdAtUtc']?.toString() ?? ''),
      );
}

class AdminSubscriptionStats {
  final int activePlans;
  final int trialDurationDays;
  final int trialUsers;
  final int subscribedUsers;

  AdminSubscriptionStats({
    required this.activePlans,
    required this.trialDurationDays,
    required this.trialUsers,
    required this.subscribedUsers,
  });

  factory AdminSubscriptionStats.fromJson(Map<String, dynamic> json) => AdminSubscriptionStats(
        activePlans: (json['activePlans'] as num?)?.toInt() ?? 0,
        trialDurationDays: (json['trialDurationDays'] as num?)?.toInt() ?? 0,
        trialUsers: (json['trialUsers'] as num?)?.toInt() ?? 0,
        subscribedUsers: (json['subscribedUsers'] as num?)?.toInt() ?? 0,
      );

  factory AdminSubscriptionStats.empty() => AdminSubscriptionStats(activePlans: 0, trialDurationDays: 0, trialUsers: 0, subscribedUsers: 0);
}

/// Mirrors backend PaymentHistoryItemDto (IPaymentOrderRepository.cs) /
/// AdminPaymentHistoryPage.tsx. GET /payments/admin/history returns the
/// full history in one call — there are no page/filter query params on
/// this endpoint today, so filtering below happens client-side.
class AdminPaymentHistoryItem {
  final String id;
  final String userId;
  final String userFullName;
  final String? userMobileNumber;
  final String planId;
  final String planName;
  final String razorpayOrderId;
  final String? razorpayPaymentId;
  final double amount;
  final String currency;
  final String status;
  final DateTime? createdAtUtc;
  final DateTime? paidAtUtc;

  AdminPaymentHistoryItem({
    required this.id,
    required this.userId,
    required this.userFullName,
    this.userMobileNumber,
    required this.planId,
    required this.planName,
    required this.razorpayOrderId,
    this.razorpayPaymentId,
    required this.amount,
    required this.currency,
    required this.status,
    this.createdAtUtc,
    this.paidAtUtc,
  });

  bool get isPaid => status.toLowerCase() == 'paid';

  factory AdminPaymentHistoryItem.fromJson(Map<String, dynamic> json) => AdminPaymentHistoryItem(
        id: json['id']?.toString() ?? '',
        userId: json['userId']?.toString() ?? '',
        userFullName: (json['userFullName']?.toString() ?? '').trim(),
        userMobileNumber: json['userMobileNumber']?.toString(),
        planId: json['planId']?.toString() ?? '',
        planName: json['planName']?.toString() ?? '',
        razorpayOrderId: json['razorpayOrderId']?.toString() ?? '',
        razorpayPaymentId: json['razorpayPaymentId']?.toString(),
        amount: (json['amount'] as num?)?.toDouble() ?? 0,
        currency: json['currency']?.toString() ?? 'INR',
        status: json['status']?.toString() ?? '',
        createdAtUtc: DateTime.tryParse(json['createdAtUtc']?.toString() ?? ''),
        paidAtUtc: json['paidAtUtc'] == null ? null : DateTime.tryParse(json['paidAtUtc'].toString()),
      );
}

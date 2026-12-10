import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../../app/theme/app_icons.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../data/models/admin_payment_history.dart';

/// Mirrors AdminPaymentHistoryPage.tsx / PaymentsController.cs:
/// GET /payments/admin/history returns the full order history in one call
/// (no page/filter params exist on the endpoint today), so search/status
/// filtering and the summary tiles are computed here on the client, same
/// as the web app. Rows are built lazily via a SliverList so the screen
/// stays smooth however large the history grows.
class AdminPaymentHistoryScreen extends StatefulWidget {
  const AdminPaymentHistoryScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<AdminPaymentHistoryScreen> createState() => _AdminPaymentHistoryScreenState();
}

class _AdminPaymentHistoryScreenState extends State<AdminPaymentHistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _loading = true;
  String? _error;
  String _search = '';
  String _status = 'All';
  List<AdminPaymentHistoryItem> _orders = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await widget.apiClient.get('payments/admin/history', authenticated: true);
      final raw = response['data'];
      final orders = raw is List
          ? raw.whereType<Map>().map((item) => AdminPaymentHistoryItem.fromJson(Map<String, dynamic>.from(item))).toList()
          : <AdminPaymentHistoryItem>[];
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString().replaceFirst('ApiException: ', '');
        _loading = false;
      });
    }
  }

  List<String> get _statusOptions {
    final found = _orders.map((o) => o.status).where((s) => s.isNotEmpty).toSet().toList()..sort();
    return ['All', ...found];
  }

  int _statusCount(String status) => _orders.where((o) => o.status.toLowerCase() == status.toLowerCase()).length;

  List<AdminPaymentHistoryItem> get _filtered {
    final term = _search.trim().toLowerCase();
    return _orders.where((order) {
      final matchesStatus = _status == 'All' || order.status.toLowerCase() == _status.toLowerCase();
      if (!matchesStatus) return false;
      if (term.isEmpty) return true;
      return [
        order.userFullName,
        order.userMobileNumber ?? '',
        order.planName,
        order.razorpayOrderId,
        order.razorpayPaymentId ?? '',
      ].join(' ').toLowerCase().contains(term);
    }).toList();
  }

  double get _totalCollected => _orders.where((o) => o.isPaid).fold(0.0, (sum, o) => sum + o.amount);

  String _formatAmount(double amount) {
    final isWhole = amount % 1 == 0;
    return '₹${isWhole ? amount.toStringAsFixed(0) : amount.toStringAsFixed(2)}';
  }

  String _formatDate(DateTime? value) {
    if (value == null) return '—';
    final date = value.toLocal();
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';
    return '${date.day.toString().padLeft(2, '0')} ${months[date.month - 1]} ${date.year}, $hour:$minute $period';
  }

  void _openDetail(AdminPaymentHistoryItem order) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppPalette.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheetContext) => _PaymentDetailSheet(order: order, formatAmount: _formatAmount, formatDate: _formatDate),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    final statusOptions = _statusOptions;
    return RefreshIndicator(
      color: AppPalette.maroon,
      onRefresh: _load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            sliver: SliverToBoxAdapter(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('MONETIZATION', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, letterSpacing: 1.8, color: AppPalette.gold, fontWeight: FontWeight.w700)),
                const SizedBox(height: 5),
                Text('Payment history', style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 5),
                const Text('Every subscription order placed through Razorpay.', style: TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.secondary)),
                const SizedBox(height: 14),
              ]),
            ),
          ),
          if (!_loading && _error == null)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              sliver: SliverToBoxAdapter(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: Row(
                    key: ValueKey('${_orders.length}-$_totalCollected'),
                    children: [
                      Expanded(child: _StatTile(label: 'Total Orders', value: '${_orders.length}')),
                      const SizedBox(width: 8),
                      Expanded(child: _StatTile(label: 'Paid Orders', value: '${_orders.where((o) => o.isPaid).length}')),
                      const SizedBox(width: 8),
                      Expanded(child: _StatTile(label: 'Collected', value: _formatAmount(_totalCollected))),
                    ],
                  ),
                ),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            sliver: SliverToBoxAdapter(
              child: Column(children: [
                TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _search = value),
                  decoration: InputDecoration(
                    hintText: 'Search user, mobile, plan or order ID',
                    prefixIcon: const Icon(AppIcons.search, color: AppPalette.secondary),
                    suffixIcon: _search.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _search = '');
                            },
                            icon: const Icon(AppIcons.close),
                          ),
                  ),
                ),
                if (!_loading && _error == null && statusOptions.length > 1) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 34,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: statusOptions.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (context, index) {
                        final status = statusOptions[index];
                        final selected = _status == status;
                        final count = status == 'All' ? _orders.length : _statusCount(status);
                        return ChoiceChip(
                          selected: selected,
                          label: Text('$status ($count)'),
                          onSelected: (_) => setState(() => _status = status),
                          selectedColor: AppPalette.maroon,
                          backgroundColor: AppPalette.background,
                          labelStyle: TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: selected ? AppPalette.surface : AppPalette.secondary, fontWeight: FontWeight.w600),
                          side: BorderSide(color: selected ? AppPalette.maroon : AppPalette.border),
                        );
                      },
                    ),
                  ),
                ],
              ]),
            ),
          ),
          if (_loading && _orders.isEmpty)
            const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: AppPalette.maroon)))),
          if (!_loading && _error != null)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
              sliver: SliverToBoxAdapter(
                child: _StateCard(message: _error!, action: TextButton.icon(onPressed: _load, icon: const Icon(AppIcons.refresh), label: const Text('Try again'))),
              ),
            ),
          if (!_loading && _error == null && _orders.isEmpty)
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 28),
              sliver: SliverToBoxAdapter(child: _StateCard(message: 'No payments have been recorded yet.')),
            ),
          if (!_loading && _error == null && _orders.isNotEmpty && filtered.isEmpty)
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 28),
              sliver: SliverToBoxAdapter(child: _StateCard(message: 'No payments match your filters.')),
            ),
          if (!_loading && _error == null && filtered.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
              sliver: SliverList.builder(
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final order = filtered[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _FadeSlideIn(
                      child: _PaymentRow(
                        order: order,
                        formatAmount: _formatAmount,
                        formatDate: _formatDate,
                        onTap: () => _openDetail(order),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

(String, Color, Color) _statusVisual(String status) {
  switch (status.toLowerCase()) {
    case 'paid':
      return ('Paid', const Color(0xFFE8F5E9), const Color(0xFF2E7D32));
    case 'failed':
      return ('Failed', const Color(0xFFFBEAEC), AppPalette.error);
    default:
      return (status.isEmpty ? 'Unknown' : status, const Color(0xFFF5EEE0), AppPalette.gold);
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppPalette.border)),
        child: Column(children: [
          Text(label, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 9, color: AppPalette.secondary), textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppPalette.darkMaroon), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
        ]),
      );
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({required this.order, required this.formatAmount, required this.formatDate, required this.onTap});
  final AdminPaymentHistoryItem order;
  final String Function(double) formatAmount;
  final String Function(DateTime?) formatDate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg) = _statusVisual(order.status);
    return Material(
      color: AppPalette.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: AppPalette.border)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(order.userFullName.isEmpty ? 'Unknown user' : order.userFullName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppPalette.ink), maxLines: 1, overflow: TextOverflow.ellipsis),
                  if ((order.userMobileNumber ?? '').isNotEmpty)
                    Text(order.userMobileNumber!, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary)),
                ]),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
                child: Text(label, style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, fontWeight: FontWeight.w700, color: fg)),
              ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: Text(order.planName, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.gold, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
              Text(formatAmount(order.amount), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppPalette.darkMaroon)),
            ]),
            const SizedBox(height: 6),
            Text(formatDate(order.createdAtUtc), style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary)),
          ]),
        ),
      ),
    );
  }
}

class _PaymentDetailSheet extends StatelessWidget {
  const _PaymentDetailSheet({required this.order, required this.formatAmount, required this.formatDate});
  final AdminPaymentHistoryItem order;
  final String Function(double) formatAmount;
  final String Function(DateTime?) formatDate;

  void _copy(BuildContext context, String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$label copied.'), duration: const Duration(seconds: 1)));
  }

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg) = _statusVisual(order.status);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: AppPalette.border, borderRadius: BorderRadius.circular(5)))),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(child: Text('Payment details', style: Theme.of(context).textTheme.titleLarge)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
                child: Text(label, style: TextStyle(fontFamily: 'sans-serif', fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
              ),
            ]),
            const SizedBox(height: 16),
            _DetailRow(label: 'User', value: order.userFullName.isEmpty ? 'Unknown user' : order.userFullName),
            if ((order.userMobileNumber ?? '').isNotEmpty) _DetailRow(label: 'Mobile', value: order.userMobileNumber!),
            _DetailRow(label: 'Plan', value: order.planName),
            _DetailRow(label: 'Amount', value: '${formatAmount(order.amount)} ${order.currency}'),
            _DetailRow(label: 'Created', value: formatDate(order.createdAtUtc)),
            _DetailRow(label: 'Paid at', value: formatDate(order.paidAtUtc)),
            _DetailRow(
              label: 'Razorpay order ID',
              value: order.razorpayOrderId.isEmpty ? '—' : order.razorpayOrderId,
              onCopy: order.razorpayOrderId.isEmpty ? null : () => _copy(context, 'Order ID', order.razorpayOrderId),
            ),
            _DetailRow(
              label: 'Razorpay payment ID',
              value: order.razorpayPaymentId ?? '—',
              onCopy: (order.razorpayPaymentId ?? '').isEmpty ? null : () => _copy(context, 'Payment ID', order.razorpayPaymentId!),
            ),
          ]),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value, this.onCopy});
  final String label;
  final String value;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 130, child: Text(label, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 12, color: AppPalette.secondary))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppPalette.ink))),
          if (onCopy != null)
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
              iconSize: 16,
              onPressed: onCopy,
              icon: const Icon(AppIcons.copy, color: AppPalette.secondary),
            ),
        ]),
      );
}

class _StateCard extends StatelessWidget {
  const _StateCard({required this.message, this.action});
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppPalette.border)),
        child: Column(children: [
          const Icon(AppIcons.paymentHistory, size: 30, color: AppPalette.gold),
          const SizedBox(height: 9),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'sans-serif', color: AppPalette.secondary, fontSize: 12)),
          if (action != null) action!,
        ]),
      );
}

/// Lightweight fade+slide-in used for lazily-built list rows: each row gets
/// its own short-lived AnimationController only while it is mounted (i.e.
/// only for rows currently on/near screen), so it stays cheap even when the
/// backing list is very large.
class _FadeSlideIn extends StatefulWidget {
  const _FadeSlideIn({required this.child});
  final Widget child;

  @override
  State<_FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<_FadeSlideIn> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 240));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, .04), end: Offset.zero).animate(curved),
        child: widget.child,
      ),
    );
  }
}

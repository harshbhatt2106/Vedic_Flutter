import 'package:flutter/material.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../data/models/admin_support_ticket.dart';

/// Mirrors AdminSupportPage.xaml.cs + AdminSupportService (AdminManagementServices.cs):
/// GET /admin/support-tickets, POST /admin/support-tickets/{id}/reply { reply }.
/// No sort/filter in MAUI — tickets render in server-returned order.
class AdminSupportScreen extends StatefulWidget {
  const AdminSupportScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<AdminSupportScreen> createState() => _AdminSupportScreenState();
}

class _AdminSupportScreenState extends State<AdminSupportScreen> {
  bool _loading = true;
  String? _error;
  List<AdminSupportTicket> _tickets = [];
  final Map<String, TextEditingController> _replyControllers = {};
  final Set<String> _sending = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _replyControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerFor(String ticketId) =>
      _replyControllers.putIfAbsent(ticketId, () => TextEditingController());

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await widget.apiClient.get('/admin/support-tickets', authenticated: true);
      final raw = response['data'];
      final items = raw is List
          ? raw.whereType<Map>().map((item) => AdminSupportTicket.fromJson(Map<String, dynamic>.from(item))).toList()
          : <AdminSupportTicket>[];
      if (!mounted) return;
      setState(() {
        _tickets = items;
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

  Future<void> _sendReply(AdminSupportTicket ticket) async {
    final controller = _controllerFor(ticket.id);
    final text = controller.text.trim();
    // MAUI silently returns (no error) when the reply box is empty.
    if (text.isEmpty) return;

    setState(() => _sending.add(ticket.id));
    try {
      await widget.apiClient.post(
        '/admin/support-tickets/${ticket.id}/reply',
        body: {'reply': text},
        authenticated: true,
      );
      controller.clear();
      await _load();
    } catch (error) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Error'),
          content: Text(error.toString().replaceFirst('ApiException: ', '')),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
        ),
      );
    } finally {
      if (mounted) setState(() => _sending.remove(ticket.id));
    }
  }

  String _date(DateTime? value) {
    if (value == null) return '';
    final date = value.toLocal();
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${date.day.toString().padLeft(2, '0')} ${months[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppPalette.maroon,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          const Text('SUPPORT', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, letterSpacing: 1.8, color: AppPalette.gold, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text('Support queries', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 14),
          if (_loading && _tickets.isEmpty)
            const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: AppPalette.maroon))),
          if (!_loading && _error != null)
            _StateCard(
              title: 'Unable to load support queries.',
              message: 'We couldn\'t load support queries. Check your connection and try again.',
              action: TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Try again')),
            ),
          if (!_loading && _error == null && _tickets.isEmpty)
            const _StateCard(title: 'No support queries yet.', message: ''),
          if (_tickets.isNotEmpty)
            ..._tickets.map((ticket) => _TicketCard(
                  ticket: ticket,
                  dateLabel: _date(ticket.createdAtUtc),
                  controller: _controllerFor(ticket.id),
                  sending: _sending.contains(ticket.id),
                  onReply: () => _sendReply(ticket),
                )),
        ],
      ),
    );
  }
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({required this.ticket, required this.dateLabel, required this.controller, required this.sending, required this.onReply});
  final AdminSupportTicket ticket;
  final String dateLabel;
  final TextEditingController controller;
  final bool sending;
  final VoidCallback onReply;

  @override
  Widget build(BuildContext context) {
    final replied = ticket.status == 'Replied';
    final statusColor = replied ? const Color(0xFF2B6B3A) : const Color(0xFF8B6000);
    final statusBg = replied ? const Color(0xFFE8F5EC) : const Color(0xFFFFF4E0);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE8DDD6)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(ticket.userName, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          [if (ticket.userMobile != null && ticket.userMobile!.isNotEmpty) ticket.userMobile, dateLabel].whereType<String>().join(' · '),
          style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.secondary),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 6, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(7)),
            child: Text(replied ? 'Replied' : 'Open', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, fontWeight: FontWeight.w700, color: statusColor)),
          ),
          if (ticket.category == 'MissingData')
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: const Color(0xFFEDE9FE), borderRadius: BorderRadius.circular(7)),
              child: const Text('Missing Data', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF5B21B6))),
            ),
        ]),
        const SizedBox(height: 10),
        Text(ticket.message, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 13.5, color: AppPalette.ink)),
        if (ticket.adminReply != null && ticket.adminReply!.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: const Color(0xFFF5EDE8), borderRadius: BorderRadius.circular(10)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('YOUR REPLY', style: TextStyle(fontFamily: 'sans-serif', fontSize: 9, letterSpacing: 1.5, color: AppPalette.gold, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(ticket.adminReply!, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 13, color: AppPalette.ink)),
            ]),
          ),
        ],
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: TextField(
              controller: controller,
              enabled: !sending,
              decoration: InputDecoration(hintText: (ticket.adminReply ?? '').isEmpty ? 'Type reply…' : 'Update reply…'),
            ),
          ),
          const SizedBox(width: 10),
          FilledButton(
            onPressed: sending ? null : onReply,
            child: sending
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppPalette.champagne))
                : const Text('Reply'),
          ),
        ]),
      ]),
    );
  }
}

class _StateCard extends StatelessWidget {
  const _StateCard({required this.title, required this.message, this.action});
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppPalette.border)),
        child: Column(children: [
          const Icon(Icons.headset_mic_outlined, size: 30, color: AppPalette.gold),
          const SizedBox(height: 9),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700), textAlign: TextAlign.center),
          if (message.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'sans-serif', color: AppPalette.secondary, fontSize: 12)),
          ],
          if (action != null) action!,
        ]),
      );
}

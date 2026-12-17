import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/brand_app_bar.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/errors/friendly_error_message.dart';

/// Razorpay checkout, embedded the same way MAUI's PaymentCheckoutPage does
/// it: load checkout.js in a WebView and open it with the order details the
/// backend returned, then watch navigation for one of two sentinel URLs the
/// page's own JS redirects to on success/cancel (Razorpay's SDK has no other
/// way to hand control back to native code). On success, verify the payment
/// server-side and pop `true` so the caller can refresh the subscription.
class PaymentCheckoutScreen extends StatefulWidget {
  const PaymentCheckoutScreen({super.key, required this.api, required this.planId, required this.planName});
  final ApiClient api;
  final String planId;
  final String planName;

  @override
  State<PaymentCheckoutScreen> createState() => _PaymentCheckoutScreenState();
}

class _PaymentCheckoutScreenState extends State<PaymentCheckoutScreen> {
  static const _successHost = 'https://vedicvivah-payment-success/';
  static const _cancelledHost = 'https://vedicvivah-payment-cancelled/';

  late final WebViewController _controller;
  bool _loading = true;
  bool _handled = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) {
          if (mounted) setState(() => _loading = false);
        },
        onNavigationRequest: (request) {
          final url = request.url;
          if (!_handled && url.startsWith(_successHost)) {
            _handled = true;
            _onSuccessUrl(url);
            return NavigationDecision.prevent;
          }
          if (!_handled && url.startsWith(_cancelledHost)) {
            _handled = true;
            if (mounted) Navigator.of(context).pop(false);
            return NavigationDecision.prevent;
          }
          return NavigationDecision.navigate;
        },
      ));
    _startOrder();
  }

  Future<void> _startOrder() async {
    try {
      final r = await widget.api.post('/payments/create-order', body: {'planId': widget.planId}, authenticated: true);
      final d = r['data'];
      if (d is! Map) throw Exception('The server did not return an order.');
      final keyId = d['keyId']?.toString() ?? '';
      final orderId = d['razorpayOrderId']?.toString() ?? '';
      final amountPaise = (d['amountPaise'] as num?)?.toInt() ?? 0;
      final currency = d['currency']?.toString() ?? 'INR';
      final planName = d['planName']?.toString() ?? widget.planName;
      if (keyId.isEmpty || orderId.isEmpty || amountPaise <= 0) {
        throw Exception('The server returned an incomplete payment order.');
      }
      await _controller.loadHtmlString(_checkoutHtml(
        keyId: keyId,
        orderId: orderId,
        amountPaise: amountPaise,
        currency: currency,
        planName: planName,
      ));
    } catch (e) {
      if (mounted) setState(() { _loading = false; _error = friendlyErrorMessage(e); });
    }
  }

  Future<void> _onSuccessUrl(String url) async {
    final query = Uri.parse(url).queryParameters;
    final orderId = query['razorpay_order_id'];
    final paymentId = query['razorpay_payment_id'];
    final signature = query['razorpay_signature'];
    if (orderId == null || orderId.isEmpty || paymentId == null || paymentId.isEmpty || signature == null || signature.isEmpty) {
      if (mounted) {
        setState(() => _error = 'Payment response was incomplete. Please contact support if the amount was deducted.');
      }
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      await widget.api.post('/payments/verify', body: {
        'razorpayOrderId': orderId,
        'razorpayPaymentId': paymentId,
        'razorpaySignature': signature,
      }, authenticated: true);
      if (!mounted) return;
      await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Payment successful'),
        content: const Text('Your plan has been activated.'),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ));
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; _error = friendlyErrorMessage(e); });
    }
  }

  String _checkoutHtml({required String keyId, required String orderId, required int amountPaise, required String currency, required String planName}) => '''
<!DOCTYPE html>
<html><head><meta name="viewport" content="width=device-width, initial-scale=1"></head>
<body style="margin:0;background:#FFFDF9;">
<script src="https://checkout.razorpay.com/v1/checkout.js"></script>
<script>
  var options = {
    key: "$keyId",
    amount: $amountPaise,
    currency: "$currency",
    name: "VedicVivah",
    description: "$planName",
    order_id: "$orderId",
    theme: { color: "#741b35" },
    handler: function (response) {
      window.location.href = "$_successHost?razorpay_payment_id=" + response.razorpay_payment_id
        + "&razorpay_order_id=" + response.razorpay_order_id
        + "&razorpay_signature=" + response.razorpay_signature;
    },
    modal: {
      ondismiss: function () {
        window.location.href = "$_cancelledHost";
      }
    }
  };
  var rzp = new Razorpay(options);
  rzp.open();
</script>
</body></html>
''';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: BrandAppBar(
        title: 'Membership Checkout',
        icon: Icons.workspace_premium_rounded,
        leading: IconButton(tooltip: 'Close checkout', onPressed: () => Navigator.of(context).pop(false), icon: const Icon(Icons.close_rounded,color:AppPalette.darkMaroon)),
      ),
      body: Stack(children: [
        WebViewWidget(controller: _controller),
        if (_loading) const Center(child: CircularProgressIndicator(color: AppPalette.maroon)),
        if (_error != null)
          Positioned(
            left: 16, right: 16, bottom: 24,
            child: Material(
              color: AppPalette.surface,
              borderRadius: BorderRadius.circular(12),
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_error!, style: const TextStyle(color: AppPalette.error)),
                  const SizedBox(height: 8),
                  Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Close'))),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

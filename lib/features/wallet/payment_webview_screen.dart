import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../core/theme/shiromeda_colors.dart';
import '../../core/utils/formatters.dart';
import '../../providers/wallet_provider.dart';

/// Opens the backend-authorized Telebirr/payment checkout URL and strictly
/// verifies transaction status against the Next.js backend before updating balance.
class PaymentWebViewScreen extends ConsumerStatefulWidget {
  const PaymentWebViewScreen({
    super.key,
    required this.checkoutUrl,
    required this.reference,
  });

  final String checkoutUrl;
  final String reference;

  @override
  ConsumerState<PaymentWebViewScreen> createState() =>
      _PaymentWebViewScreenState();
}

class _PaymentWebViewScreenState extends ConsumerState<PaymentWebViewScreen> {
  late final WebViewController _controller;
  bool _verifying = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final url = request.url.toLowerCase();
            if (url.contains('callback') ||
                url.contains('payment-complete') ||
                url.contains('return')) {
              _verifyWithBackend();
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.checkoutUrl));
  }

  Future<void> _verifyWithBackend() async {
    if (_verifying) return;
    setState(() => _verifying = true);
    final res =
        await ref.read(walletProvider.notifier).verifyTopUp(widget.reference);
    if (!mounted) return;
    setState(() => _verifying = false);

    if (res == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ref.read(walletProvider).error ?? 'Payment verification failed.',
          ),
        ),
      );
      return;
    }

    if (res.verified) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Top-Up Confirmed'),
          content: Text(
            res.newBalance != null
                ? 'Your payment was verified. New wallet balance: ${Formatters.etb(res.newBalance!)}'
                : 'Your wallet top-up has been verified and credited.',
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context);
              },
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.message ??
                'Payment status: ${res.status}. Complete checkout then tap Verify.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Complete Payment'),
        actions: [
          IconButton(
            tooltip: 'Open in Browser',
            icon: const Icon(Icons.open_in_new_rounded),
            onPressed: () => launchUrl(
              Uri.parse(widget.checkoutUrl),
              mode: LaunchMode.externalApplication,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_verifying)
            const LinearProgressIndicator(
              color: ShiromedaColors.ethiopianGold,
            ),
          Expanded(child: WebViewWidget(controller: _controller)),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: ElevatedButton.icon(
            onPressed: _verifying ? null : _verifyWithBackend,
            icon: const Icon(Icons.verified_outlined),
            label: Text(
              _verifying
                  ? 'Verifying with Server...'
                  : 'I Completed Payment • Verify',
            ),
          ),
        ),
      ),
    );
  }
}

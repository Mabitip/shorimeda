import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/shiromeda_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/wallet_model.dart';
import '../../providers/core_providers.dart';
import '../../providers/wallet_provider.dart';
import '../../widgets/state_views.dart';

class TransactionDetailScreen extends ConsumerStatefulWidget {
  const TransactionDetailScreen({
    super.key,
    required this.transactionId,
    this.initialTransaction,
  });

  final String transactionId;
  final WalletTransaction? initialTransaction;

  @override
  ConsumerState<TransactionDetailScreen> createState() =>
      _TransactionDetailScreenState();
}

class _TransactionDetailScreenState
    extends ConsumerState<TransactionDetailScreen> {
  WalletTransaction? _tx;
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tx = widget.initialTransaction;
    if (_tx == null) {
      _loadDetail();
    }
  }

  Future<void> _loadDetail() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final fetched = await ref
          .read(walletRepositoryProvider)
          .fetchTransactionDetail(widget.transactionId);
      if (!mounted) return;
      setState(() {
        _tx = fetched;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.message;
      });
    }
  }

  Future<void> _verifyPending() async {
    final reference = _tx?.reference ?? _tx?.id;
    if (reference == null || reference.isEmpty) return;

    final res = await ref.read(walletProvider.notifier).verifyTopUp(reference);
    if (!mounted) return;
    if (res == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ref.read(walletProvider).error ?? 'Unable to verify status.',
          ),
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: res.verified
            ? ShiromedaColors.deepGreen
            : ShiromedaColors.ethiopianGoldDark,
        content: Text(
          res.message ??
              (res.verified
                  ? 'Payment verified and wallet credited!'
                  : 'Transaction status: ${res.status}'),
        ),
      ),
    );
    if (res.verified) {
      _loadDetail();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _tx == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Transaction Detail')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null && _tx == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Transaction Detail')),
        body: ErrorStateView(message: _error!, onRetry: _loadDetail),
      );
    }

    final tx = _tx!;
    final isProcessing = ref.watch(walletProvider).isProcessing;
    final statusColor = switch (tx.status) {
      WalletTransactionStatus.completed => ShiromedaColors.success,
      WalletTransactionStatus.failed ||
      WalletTransactionStatus.cancelled =>
        ShiromedaColors.error,
      WalletTransactionStatus.refunded => ShiromedaColors.info,
      WalletTransactionStatus.pending => ShiromedaColors.ethiopianGoldDark,
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Transaction Detail')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: statusColor.withValues(alpha: 0.14),
                    child: Icon(
                      tx.isCredit
                          ? Icons.arrow_downward_rounded
                          : Icons.arrow_upward_rounded,
                      color: statusColor,
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${tx.isCredit ? '+' : '-'}${Formatters.etb(tx.amount)}',
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      tx.status.label,
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Column(
              children: [
                _DetailRow(
                  label: 'Transaction ID',
                  value: tx.id,
                  canCopy: true,
                ),
                const Divider(),
                if (tx.reference != null) ...[
                  _DetailRow(
                    label: 'Reference',
                    value: tx.reference!,
                    canCopy: true,
                  ),
                  const Divider(),
                ],
                _DetailRow(label: 'Type', value: tx.type.label),
                const Divider(),
                _DetailRow(
                  label: 'Payment Method',
                  value: tx.provider ?? 'Shiromeda Wallet',
                ),
                const Divider(),
                _DetailRow(
                  label: 'Date',
                  value: Formatters.dateTimeShort(tx.createdAt),
                ),
                const Divider(),
                _DetailRow(label: 'Description', value: tx.description),
              ],
            ),
          ),
          if (tx.status == WalletTransactionStatus.pending &&
              (tx.reference != null || tx.id.isNotEmpty)) ...[
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: isProcessing ? null : _verifyPending,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(
                isProcessing
                    ? 'Checking Status...'
                    : 'Check Transaction Status',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.canCopy = false,
  });

  final String label;
  final String value;
  final bool canCopy;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      title: Text(label, style: Theme.of(context).textTheme.bodySmall),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 190),
            child: Text(
              value.isEmpty ? '—' : value,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          if (canCopy && value.isNotEmpty) ...[
            const SizedBox(width: 6),
            IconButton(
              icon: const Icon(Icons.copy_rounded, size: 16),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: value));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Copied to clipboard')),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

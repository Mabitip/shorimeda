import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/shiromeda_palette.dart';
import '../../core/utils/formatters.dart';
import '../../models/wallet_model.dart';
import '../../providers/wallet_provider.dart';
import '../../widgets/skeleton_loader.dart';
import '../../widgets/state_views.dart';

class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(walletProvider.notifier).loadWallet());
  }

  @override
  Widget build(BuildContext context) {
    final wallet = ref.watch(walletProvider);
    final summary = wallet.summary;
    final palette = context.palette;

    return Scaffold(
      appBar: AppBar(title: const Text('Shiromeda Wallet')),
      body: RefreshIndicator(
        color: palette.primaryGreen,
        onRefresh: () => ref.read(walletProvider.notifier).loadWallet(),
        child: wallet.isLoading && summary == null
            ? const Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  children: [
                    SkeletonBox(
                      height: 190,
                      width: double.infinity,
                      borderRadius: 20,
                    ),
                    SizedBox(height: 16),
                    SkeletonBox(height: 70, width: double.infinity),
                    SizedBox(height: 12),
                    SkeletonBox(height: 70, width: double.infinity),
                  ],
                ),
              )
            : wallet.error != null && summary == null
                ? ErrorStateView(
                    message: wallet.error!,
                    onRetry: () =>
                        ref.read(walletProvider.notifier).loadWallet(),
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (wallet.isFromCache) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: palette.warningSoft,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: palette.warning.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.cloud_off_rounded,
                                color: palette.warning,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  wallet.lastUpdated != null
                                      ? 'Offline cached balance • Last updated ${Formatters.dateTimeShort(wallet.lastUpdated)}. Connect online before spending or topping up.'
                                      : 'Offline cached balance. Connect online to verify balance.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: palette.warning,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      // Wallet Balance Card: Deep Green in Light Mode, Elevated Surface + Subtle Border in Dark Mode
                      Container(
                        decoration: BoxDecoration(
                          color: palette.isDark
                              ? palette.elevatedSurface
                              : ShiromedaColors.deepGreen,
                          borderRadius: BorderRadius.circular(18),
                          border: palette.isDark
                              ? Border.all(color: palette.border)
                              : null,
                        ),
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.account_balance_wallet_rounded,
                                  color: ShiromedaColors.ethiopianGold,
                                  size: 18,
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'Available Balance',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              Formatters.etb(summary?.balance ?? 0),
                              style: const TextStyle(
                                color: ShiromedaColors.white,
                                fontSize: 30,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                _StatChip(
                                  label: 'Total Deposited',
                                  value: Formatters.etb(
                                    summary?.totalTopUps ?? 0,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                _StatChip(
                                  label: 'Total Spent',
                                  value: Formatters.etb(
                                    summary?.totalPostingDeductions ?? 0,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                _StatChip(
                                  label: 'Pending Top-Ups',
                                  value:
                                      '${summary?.pendingTopUpCount ?? 0} (${Formatters.etb(summary?.pendingAmount ?? 0)})',
                                ),
                                const SizedBox(width: 12),
                                _StatChip(
                                  label: 'Rejected Top-Ups',
                                  value: '${summary?.rejectedTopUpCount ?? 0}',
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor:
                                          ShiromedaColors.ethiopianGold,
                                      foregroundColor:
                                          ShiromedaColors.deepGreenDark,
                                      minimumSize: const Size(0, 44),
                                    ),
                                    onPressed: () async {
                                      await context.push('/wallet/top-up');
                                      if (mounted) {
                                        ref
                                            .read(walletProvider.notifier)
                                            .loadWallet();
                                      }
                                    },
                                    icon: const Icon(
                                      Icons.add_circle_outline,
                                      size: 18,
                                    ),
                                    label: const Text('Top Up'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: Colors.transparent,
                                      foregroundColor: ShiromedaColors.white,
                                      side: const BorderSide(
                                        color: Colors.white54,
                                      ),
                                      minimumSize: const Size(0, 44),
                                    ),
                                    onPressed: () =>
                                        context.push('/wallet/transactions'),
                                    icon: const Icon(
                                      Icons.receipt_long_outlined,
                                      size: 18,
                                    ),
                                    label: const Text('History'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: palette.greenSoft,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: palette.primaryGreen.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.verified_user_outlined,
                              color: palette.primaryGreen,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'How Wallet Top-Up Works: Send payment via an approved Ethiopian method, upload your receipt screenshot for automatic OCR detection, confirm your Transaction ID, and receive your ETB balance once verified by our finance team.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.4,
                                  color: palette.primaryGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (wallet.topUpRequests.isNotEmpty) ...[
                        const SizedBox(height: 22),
                        Text(
                          'Top-Up Verification Requests',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        ...wallet.topUpRequests.take(5).map(
                              (req) => _TopUpRequestCard(req: req),
                            ),
                      ],
                      const SizedBox(height: 22),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Recent Transactions',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          TextButton(
                            onPressed: () =>
                                context.push('/wallet/transactions'),
                            child: const Text('View All'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      if (wallet.transactions.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 28),
                          child: EmptyStateView(
                            icon: Icons.receipt_long_outlined,
                            title: 'No transactions yet',
                            subtitle:
                                'Top-ups via Telebirr and paid listing deductions will appear here.',
                          ),
                        )
                      else
                        ...wallet.transactions
                            .take(6)
                            .map((tx) => WalletTransactionTile(tx: tx)),
                    ],
                  ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: palette.isDark
              ? palette.cardBackground
              : ShiromedaColors.deepGreenDark.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: const TextStyle(
                color: ShiromedaColors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class WalletTransactionTile extends StatelessWidget {
  const WalletTransactionTile({super.key, required this.tx});
  final WalletTransaction tx;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isCredit = tx.isCredit;
    final statusColor = switch (tx.status) {
      WalletTransactionStatus.completed => palette.success,
      WalletTransactionStatus.failed ||
      WalletTransactionStatus.cancelled =>
        palette.error,
      WalletTransactionStatus.refunded => palette.info,
      WalletTransactionStatus.pending => palette.warning,
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: () => context.push('/wallet/transactions/${tx.id}', extra: tx),
        leading: CircleAvatar(
          backgroundColor: isCredit ? palette.greenSoft : palette.warningSoft,
          child: Icon(
            isCredit ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
            color: isCredit ? palette.primaryGreen : palette.warning,
          ),
        ),
        title: Text(
          tx.description,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${tx.provider ?? tx.type.label} • ${Formatters.dateTimeShort(tx.createdAt)}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${isCredit ? '+' : '-'}${Formatters.etb(tx.amount)}',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: isCredit
                    ? palette.primaryGreen
                    : palette.primaryText,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              tx.status.label.toUpperCase(),
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: statusColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopUpRequestCard extends StatelessWidget {
  const _TopUpRequestCard({required this.req});
  final WalletTopUpRequestModel req;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final statusColor = switch (req.verificationStatus) {
      'APPROVED' => palette.success,
      'REJECTED' || 'DUPLICATE_DETECTED' => palette.error,
      'SUSPICIOUS' || 'OCR_FAILED' => palette.warning,
      _ => palette.info,
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${req.providerName} • ${Formatters.etb(req.requestedAmount)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    req.humanStatusLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              [
                if (req.transactionReference != null)
                  'Ref: ${req.transactionReference}',
                if (req.ocrConfidence > 0)
                  'OCR: ${req.ocrConfidence.toStringAsFixed(0)}%',
                Formatters.dateTimeShort(req.createdAt),
              ].join(' • '),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (req.rejectionReason != null &&
                req.rejectionReason!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Reason: ${req.rejectionReason}',
                style: TextStyle(
                  fontSize: 12,
                  color: palette.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ] else if (req.adminNote != null &&
                req.adminNote!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Finance note: ${req.adminNote}',
                style: TextStyle(
                  fontSize: 12,
                  color: palette.primaryGreen,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

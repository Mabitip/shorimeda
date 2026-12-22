import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/shiromeda_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/wallet_model.dart';
import '../../providers/wallet_provider.dart';
import '../../widgets/state_views.dart';
import 'wallet_screen.dart';

class TransactionHistoryScreen extends ConsumerStatefulWidget {
  const TransactionHistoryScreen({super.key});

  @override
  ConsumerState<TransactionHistoryScreen> createState() =>
      _TransactionHistoryScreenState();
}

class _TransactionHistoryScreenState
    extends ConsumerState<TransactionHistoryScreen> {
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(walletProvider.notifier).loadTransactionsOnly(),
    );
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      ref.read(walletProvider.notifier).loadMoreTransactions();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _pickDateRange() async {
    final current = ref.read(walletProvider).dateRangeFilter;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2023),
      lastDate: DateTime.now(),
      initialDateRange: current,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(ctx).colorScheme.copyWith(
                primary: ShiromedaColors.deepGreen,
              ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      ref.read(walletProvider.notifier).loadTransactionsOnly(dateRange: picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wallet = ref.watch(walletProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Transaction History'),
        actions: [
          IconButton(
            tooltip: 'Filter by Date',
            icon: Icon(
              wallet.dateRangeFilter != null
                  ? Icons.date_range_rounded
                  : Icons.calendar_today_outlined,
              color: wallet.dateRangeFilter != null
                  ? ShiromedaColors.ethiopianGold
                  : null,
            ),
            onPressed: _pickDateRange,
          ),
          if (wallet.dateRangeFilter != null)
            IconButton(
              tooltip: 'Clear Date Filter',
              icon: const Icon(Icons.close_rounded),
              onPressed: () => ref
                  .read(walletProvider.notifier)
                  .loadTransactionsOnly(clearDateRange: true),
            ),
        ],
      ),
      body: Column(
        children: [
          if (wallet.dateRangeFilter != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: ShiromedaColors.deepGreenSoft,
              child: Text(
                'Filtered: ${Formatters.dateShort(wallet.dateRangeFilter!.start)} – ${Formatters.dateShort(wallet.dateRangeFilter!.end)}',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: ShiromedaColors.deepGreen,
                ),
              ),
            ),
          SizedBox(
            height: 52,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('All'),
                    selected: wallet.typeFilter == null,
                    onSelected: (_) => ref
                        .read(walletProvider.notifier)
                        .loadTransactionsOnly(clearType: true),
                  ),
                ),
                ...[
                  WalletTransactionType.topUp,
                  WalletTransactionType.postDeduction,
                  WalletTransactionType.refund,
                  WalletTransactionType.other,
                ].map(
                  (type) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(type.label),
                      selected: wallet.typeFilter == type,
                      onSelected: (_) => ref
                          .read(walletProvider.notifier)
                          .loadTransactionsOnly(type: type),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: wallet.isLoading && wallet.transactions.isEmpty
                ? const Center(
                    child: CircularProgressIndicator(
                      color: ShiromedaColors.deepGreen,
                    ),
                  )
                : wallet.error != null && wallet.transactions.isEmpty
                    ? ErrorStateView(
                        message: wallet.error!,
                        onRetry: () => ref
                            .read(walletProvider.notifier)
                            .loadTransactionsOnly(),
                      )
                    : wallet.transactions.isEmpty
                        ? const EmptyStateView(
                            icon: Icons.receipt_long_outlined,
                            title: 'No matching transactions',
                            subtitle:
                                'Adjust your filters or complete a wallet top-up.',
                          )
                        : RefreshIndicator(
                            color: ShiromedaColors.deepGreen,
                            onRefresh: () => ref
                                .read(walletProvider.notifier)
                                .loadTransactionsOnly(),
                            child: ListView.builder(
                              controller: _scrollController,
                              padding: const EdgeInsets.all(16),
                              itemCount: wallet.transactions.length +
                                  (wallet.isLoadingMore ? 1 : 0),
                              itemBuilder: (context, index) {
                                if (index >= wallet.transactions.length) {
                                  return const Padding(
                                    padding: EdgeInsets.all(16),
                                    child: Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  );
                                }
                                return WalletTransactionTile(
                                  tx: wallet.transactions[index],
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}

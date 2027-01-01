import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/shiromeda_palette.dart';
import '../../core/utils/formatters.dart';
import '../../models/order_model.dart';
import '../../providers/core_providers.dart';
import '../../widgets/shiromeda_image.dart';
import '../../widgets/state_views.dart';

class OrderDetailScreen extends ConsumerStatefulWidget {
  const OrderDetailScreen({
    super.key,
    required this.orderId,
    this.initialOrder,
  });

  final String orderId;
  final OrderModel? initialOrder;

  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  OrderModel? _order;
  List<OrderTrackingStep> _trackingSteps = const [];
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _order = widget.initialOrder;
    _trackingSteps = widget.initialOrder?.trackingSteps ?? const [];
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    final repo = ref.read(orderRepositoryProvider);
    try {
      final order = await repo.fetchOrderDetail(widget.orderId);
      var steps = order.trackingSteps;
      if (steps.isEmpty) {
        try {
          steps = await repo.fetchOrderTracking(widget.orderId);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _order = order;
        _trackingSteps = steps;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        if (_order == null) _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _order == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Order Detail')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null && _order == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Order Detail')),
        body: ErrorStateView(message: _error!, onRetry: _load),
      );
    }

    final order = _order!;
    return Scaffold(
      appBar: AppBar(title: Text('Order #${order.orderNumber}')),
      body: RefreshIndicator(
        color: context.palette.primaryGreen,
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                onTap: order.productId != null
                    ? () => context.push('/product/${order.productId}')
                    : null,
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: order.productImage != null &&
                            order.productImage!.isNotEmpty
                        ? ShiromedaImage(
                            source: order.productImage,
                            fit: BoxFit.cover,
                            memCacheWidth: 160,
                          )
                        : Container(
                            color: context.palette.inputBackground,
                            child: const Icon(Icons.checkroom_outlined),
                          ),
                  ),
                ),
                title: Text(
                  order.productTitle,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  'Qty: ${order.quantity} • ${Formatters.etb(order.totalAmount)}',
                ),
                trailing: Text(
                  order.status.label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: ShiromedaColors.deepGreen,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Column(
                children: [
                  ListTile(
                    dense: true,
                    title: const Text('Order Date'),
                    trailing: Text(Formatters.dateTimeShort(order.createdAt)),
                  ),
                  if (order.paymentMethod != null) ...[
                    const Divider(),
                    ListTile(
                      dense: true,
                      title: const Text('Payment Method'),
                      trailing: Text(order.paymentMethod!),
                    ),
                  ],
                  if (order.shippingAddress != null) ...[
                    const Divider(),
                    ListTile(
                      dense: true,
                      title: const Text('Delivery Address'),
                      trailing: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 190),
                        child: Text(
                          order.shippingAddress!,
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ),
                  ],
                  if (order.trackingNumber != null) ...[
                    const Divider(),
                    ListTile(
                      dense: true,
                      title: const Text('Tracking Number'),
                      trailing: Text(order.trackingNumber!),
                    ),
                  ],
                ],
              ),
            ),
            if (_trackingSteps.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                'Order Tracking',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      for (var i = 0; i < _trackingSteps.length; i++)
                        _TrackingStepTile(
                          step: _trackingSteps[i],
                          isLast: i == _trackingSteps.length - 1,
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TrackingStepTile extends StatelessWidget {
  const _TrackingStepTile({required this.step, required this.isLast});

  final OrderTrackingStep step;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final color = step.isCompleted
        ? ShiromedaColors.deepGreen
        : ShiromedaColors.mutedText;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Icon(
              step.isCompleted
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked,
              size: 20,
              color: color,
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 36,
                color: color.withValues(alpha: 0.4),
              ),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: step.isCompleted ? null : ShiromedaColors.mutedText,
                  ),
                ),
                if (step.description != null)
                  Text(
                    step.description!,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                if (step.timestamp != null)
                  Text(
                    Formatters.dateTimeShort(step.timestamp),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

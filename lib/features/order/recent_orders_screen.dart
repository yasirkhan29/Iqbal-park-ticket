import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/formatters.dart';
import '../../core/widgets/glass_button.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/order_line.dart';
import '../../models/order_record.dart';
import '../../models/app_enums.dart';
import '../../providers/app_controller.dart';
import '../../providers/food_order_provider.dart';
import 'order_return_dialog.dart';

/// Recent Ticket Booking / Food POS sales — return from here after booking.
class RecentOrdersScreen extends StatefulWidget {
  const RecentOrdersScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<RecentOrdersScreen> createState() => _RecentOrdersScreenState();
}

class _RecentOrdersScreenState extends State<RecentOrdersScreen> {
  OrderSource? _sourceFilter;
  String? _expandedId;

  static const int _limit = 80;

  List<OrderRecord> get _orders {
    Iterable<OrderRecord> list = widget.controller.orders.where(
      (OrderRecord o) =>
          !o.isReturnOrder && o.lines.any((OrderLine l) => l.quantity > 0),
    );
    if (_sourceFilter != null) {
      list = list.where((OrderRecord o) => o.source == _sourceFilter);
    }
    final List<OrderRecord> out = list.toList();
    if (out.length > _limit) {
      return out.sublist(0, _limit);
    }
    return out;
  }

  Future<void> _returnOrder(OrderRecord order) async {
    final OrderRecord? ret = await showOrderReturnDialog(
      context: context,
      controller: widget.controller,
      order: order,
      foodOrderProvider: context.read<FoodOrderProvider>(),
    );
    if (!mounted || ret == null) return;
    setState(() {});
    final String syncNote = ret.savedOffline || ret.isOfflineSale
        ? ' (queued offline — will sync)'
        : ' (posted to save_order)';
    showGlassSnackBar(
      context,
      'Return saved (${ret.orderId}). Amount PKR ${ret.total.toStringAsFixed(0)}$syncNote',
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, Widget? _) {
        final List<OrderRecord> orders = _orders;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Recent orders from Ticket Booking and Food POS. Tap Return to refund items.',
              style: TextStyle(fontSize: 14, color: AppUi.muted(context)),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilterChip(
                  label: const Text('All'),
                  selected: _sourceFilter == null,
                  onSelected: (_) => setState(() => _sourceFilter = null),
                ),
                FilterChip(
                  label: Text(OrderSource.ticketBooking.label),
                  selected: _sourceFilter == OrderSource.ticketBooking,
                  onSelected: (_) => setState(
                    () => _sourceFilter = OrderSource.ticketBooking,
                  ),
                ),
                FilterChip(
                  label: Text(OrderSource.foodPos.label),
                  selected: _sourceFilter == OrderSource.foodPos,
                  onSelected: (_) =>
                      setState(() => _sourceFilter = OrderSource.foodPos),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Expanded(
              child: orders.isEmpty
                  ? Center(
                      child: Text(
                        'No recent orders yet.',
                        style: TextStyle(color: AppUi.muted(context)),
                      ),
                    )
                  : ListView.separated(
                      itemCount: orders.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (BuildContext context, int i) {
                        return _OrderCard(
                          order: orders[i],
                          controller: widget.controller,
                          expanded: _expandedId == orders[i].orderId,
                          onToggle: () => setState(() {
                            final String id = orders[i].orderId;
                            _expandedId = _expandedId == id ? null : id;
                          }),
                          onReturn: () => _returnOrder(orders[i]),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.controller,
    required this.expanded,
    required this.onToggle,
    required this.onReturn,
  });

  final OrderRecord order;
  final AppController controller;
  final bool expanded;
  final VoidCallback onToggle;
  final VoidCallback onReturn;

  bool get _canReturn => order.lines.any(
        (OrderLine l) => controller.returnableQty(order, l) > 0,
      );

  @override
  Widget build(BuildContext context) {
    final String itemsPreview = order.lines
        .where((OrderLine l) => l.quantity > 0)
        .map((OrderLine l) => '${l.itemName}×${l.quantity}')
        .join(', ');

    return GlassPane(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(10),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        order.orderId,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppUi.ink(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${formatDateTimeCompact(order.createdAt)} · ${order.source.label} · ${order.paymentMethod.label}',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppUi.muted(context),
                        ),
                      ),
                      if (!expanded) ...<Widget>[
                        const SizedBox(height: 4),
                        Text(
                          itemsPreview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppUi.ink(context),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Text(
                  'PKR ${order.total.toStringAsFixed(0)}',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppUi.ink(context),
                  ),
                ),
                Icon(
                  expanded
                      ? Icons.expand_less
                      : Icons.expand_more,
                  color: AppUi.muted(context),
                ),
              ],
            ),
          ),
          if (expanded) ...<Widget>[
            const SizedBox(height: 10),
            ...order.lines.where((OrderLine l) => l.quantity > 0).map(
              (OrderLine l) {
                final int left = controller.returnableQty(order, l);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          l.itemName,
                          style: TextStyle(color: AppUi.ink(context)),
                        ),
                      ),
                      Text(
                        '×${l.quantity}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppUi.ink(context),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Left $left',
                        style: TextStyle(
                          fontSize: 12,
                          color: left > 0
                              ? AppUi.muted(context)
                              : const Color(0xFFE85D5D),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'PKR ${l.lineTotal.toStringAsFixed(0)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppUi.ink(context),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: GlassButton(
              label: _canReturn ? 'Return' : 'Fully returned',
              icon: Icons.undo_outlined,
              tone: GlassButtonTone.danger,
              onPressed: _canReturn ? onReturn : null,
            ),
          ),
        ],
      ),
    );
  }
}

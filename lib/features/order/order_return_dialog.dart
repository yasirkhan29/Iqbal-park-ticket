import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/glass_button.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/food_menu_item.dart';
import '../../models/food_variant.dart';
import '../../models/order_line.dart';
import '../../models/order_record.dart';
import '../../providers/app_controller.dart';
import '../../providers/food_order_provider.dart';

/// Shows qty-per-line return UI, saves locally, then POSTs the same
/// `/mobile/save_order` payload used by Ticket Booking / Food POS
/// (`is_return: true`, negative quantities).
///
/// Returns the saved return order, or `null` if cancelled / nothing returned.
Future<OrderRecord?> showOrderReturnDialog({
  required BuildContext context,
  required AppController controller,
  required OrderRecord order,
  FoodOrderProvider? foodOrderProvider,
}) async {
  final Map<String, int> qty = <String, int>{
    for (final OrderLine l in order.lines)
      if (l.quantity > 0) l.itemId: 0,
  };

  final bool? confirmed = await showGlassDialog<bool>(
    context: context,
    builder: (BuildContext ctx) {
      return StatefulBuilder(
        builder: (
          BuildContext ctx,
          void Function(void Function()) setDialogState,
        ) {
          double previewTotal = 0;
          for (final OrderLine l in order.lines) {
            if (l.quantity <= 0) continue;
            final int q = qty[l.itemId] ?? 0;
            previewTotal += l.unitPrice * q;
          }

          return GlassPane(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      'Return — ${order.orderId}',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppUi.ink(ctx),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Select how many units to return from this order.',
                      style: TextStyle(color: AppUi.muted(ctx), fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    ...order.lines.where((OrderLine l) => l.quantity > 0).map(
                      (OrderLine l) {
                        final int max = controller.returnableQty(order, l);
                        final int selected = qty[l.itemId] ?? 0;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      l.itemName,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: AppUi.ink(ctx),
                                      ),
                                    ),
                                    Text(
                                      'Sold ${l.quantity} · Left $max · PKR ${l.unitPrice.toStringAsFixed(0)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppUi.muted(ctx),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: selected > 0
                                    ? () => setDialogState(
                                          () => qty[l.itemId] = selected - 1,
                                        )
                                    : null,
                                icon: Icon(
                                  Icons.remove_circle_outline,
                                  color: AppUi.ink(ctx),
                                ),
                              ),
                              SizedBox(
                                width: 28,
                                child: Text(
                                  '$selected',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppUi.ink(ctx),
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: selected < max
                                    ? () => setDialogState(
                                          () => qty[l.itemId] = selected + 1,
                                        )
                                    : null,
                                icon: Icon(
                                  Icons.add_circle_outline,
                                  color: AppUi.ink(ctx),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Return total: PKR ${previewTotal.toStringAsFixed(0)}',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFE85D5D),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: GlassButton(
                            label: 'Cancel',
                            expand: true,
                            tone: GlassButtonTone.secondary,
                            onPressed: () => Navigator.of(ctx).pop(false),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: GlassButton(
                            label: 'Confirm Return',
                            expand: true,
                            tone: GlassButtonTone.danger,
                            onPressed: () {
                              final bool any =
                                  qty.values.any((int q) => q > 0);
                              if (!any) {
                                showGlassSnackBar(
                                  ctx,
                                  'Select at least 1 unit to return.',
                                  error: true,
                                );
                                return;
                              }
                              Navigator.of(ctx).pop(true);
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );

  if (confirmed != true) return null;

  // Same-day entries only: refuse when the PC date was changed.
  final String? clockError = controller.saleClockError();
  if (clockError != null) {
    if (context.mounted) {
      showGlassSnackBar(context, clockError, error: true);
    }
    return null;
  }

  final OrderRecord? ret = await controller.createReturnFromOrder(
    original: order,
    returnQtys: qty,
  );
  if (ret == null) {
    if (context.mounted) {
      showGlassSnackBar(
        context,
        'Nothing left to return on this order.',
        error: true,
      );
    }
    return null;
  }

  // Same POST as POS / Ticket Booking: save_order with negative qty.
  final FoodOrderProvider? provider =
      foodOrderProvider ??
      (context.mounted ? context.read<FoodOrderProvider>() : null);
  if (provider == null) return ret;

  final int? userId = int.tryParse(controller.currentUser?.id ?? '');
  if (userId == null) {
    if (context.mounted) {
      showGlassSnackBar(
        context,
        'Return saved locally. Login user missing for backend sync.',
        error: true,
      );
    }
    return ret;
  }

  final DateTime now = ret.createdAt;
  final String margeId = now.microsecondsSinceEpoch.toString();
  final Map<String, dynamic> payload = <String, dynamic>{
    'orders': <Map<String, dynamic>>[
      <String, dynamic>{
        'order_date': _formatDate(now),
        'order_time': _formatTime(now),
        'marge_order_id': margeId,
        'user_by': userId,
        'total_amount': ret.total,
        'paid_amount': ret.total,
        'discount': 0,
        'is_return': true,
        'sub': ret.lines
            .map(
              (OrderLine line) => <String, dynamic>{
                'product_id': int.tryParse(line.itemId) ?? 0,
                'varient_id': _resolveVariantId(provider, line),
                'quantity': line.quantity, // negative for return
                'price': line.unitPrice,
              },
            )
            .toList(),
      },
    ],
  };

  try {
    final FoodOrderSaveResult result = await provider.saveOrder(payload);
    if (result.queuedOffline) {
      final OrderRecord offlineMarked = ret.copyWith(savedOffline: true);
      await controller.replacePlacedOrder(
        oldOrderId: ret.orderId,
        order: offlineMarked,
      );
      return offlineMarked;
    }
  } catch (error) {
    if (context.mounted) {
      showGlassSnackBar(
        context,
        'Return saved locally. Backend sync failed: $error',
        error: true,
        duration: const Duration(seconds: 5),
      );
    }
  }

  return ret;
}

int _resolveVariantId(FoodOrderProvider provider, OrderLine line) {
  final FoodMenuItem? item = provider.items.cast<FoodMenuItem?>().firstWhere(
        (FoodMenuItem? m) => m?.id == line.itemId,
        orElse: () => null,
      );
  if (item == null) return 0;

  final FoodVariant match = item.variants.cast<FoodVariant?>().firstWhere(
        (FoodVariant? v) => v != null && (v.price - line.unitPrice).abs() < 0.01,
        orElse: () => null,
      ) ??
      item.defaultVariant;
  return int.tryParse(match.id) ?? 0;
}

String _formatDate(DateTime value) {
  final String month = value.month.toString().padLeft(2, '0');
  final String day = value.day.toString().padLeft(2, '0');
  return '${value.year}-$month-$day';
}

String _formatTime(DateTime value) {
  final String hour = value.hour.toString().padLeft(2, '0');
  final String minute = value.minute.toString().padLeft(2, '0');
  final String second = value.second.toString().padLeft(2, '0');
  return '$hour:$minute:$second';
}

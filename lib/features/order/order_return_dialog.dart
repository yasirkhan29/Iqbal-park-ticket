import 'package:flutter/material.dart';

import '../../core/widgets/glass_button.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/order_line.dart';
import '../../models/order_record.dart';
import '../../providers/app_controller.dart';

/// Shows qty-per-line return UI and saves via [AppController.createReturnFromOrder].
/// Returns the saved return order, or `null` if cancelled / nothing returned.
Future<OrderRecord?> showOrderReturnDialog({
  required BuildContext context,
  required AppController controller,
  required OrderRecord order,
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

  final OrderRecord? ret = await controller.createReturnFromOrder(
    original: order,
    returnQtys: qty,
  );
  if (ret == null && context.mounted) {
    showGlassSnackBar(
      context,
      'Nothing left to return on this order.',
      error: true,
    );
  }
  return ret;
}

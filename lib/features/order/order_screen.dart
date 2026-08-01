import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/services/food_order_api_service.dart';
import '../../core/widgets/glass_button.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/app_enums.dart';
import '../../models/category.dart';
import '../../models/food_menu_item.dart';
import '../../models/food_variant.dart';
import '../../models/order_line.dart';
import '../../models/order_record.dart';
import '../../models/ticket_record.dart';
import '../../providers/app_controller.dart';
import '../../providers/food_order_provider.dart';
import '../printer/print_dialog.dart';

/// Live ordering screen backed by the remote food list and save order APIs.
///
/// [ticketsMode] `true` = Ticket Booking, `false` = Food POS.
class OrderScreen extends StatefulWidget {
  const OrderScreen({
    super.key,
    required this.controller,
    this.ticketsMode = true,
  });

  final AppController controller;
  final bool ticketsMode;

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  final Map<String, _SelectedFoodLine> _selected =
      <String, _SelectedFoodLine>{};
  final TextEditingController _search = TextEditingController();
  String _searchQuery = '';
  String? _categoryFilter;
  String? _lastSavedSummary;

  /// Quick Order: only one order may sit in the print queue at a time.
  bool _printQueueBusy = false;

  bool get _showTickets => widget.ticketsMode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<FoodOrderProvider>().load();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<FoodMenuItem> _filteredItems(FoodOrderProvider provider) {
    return provider.items.where((FoodMenuItem item) {
      if (item.isTicket != _showTickets) return false;
      if (_categoryFilter != null && item.categoryId != _categoryFilter) {
        return false;
      }
      if (_searchQuery.isEmpty) return true;
      final String query = _searchQuery.toLowerCase();
      return item.title.toLowerCase().contains(query) ||
          item.category.toLowerCase().contains(query);
    }).toList();
  }

  int _qty(String itemId) => _selected[itemId]?.quantity ?? 0;

  double get _total {
    return _selected.values.fold<double>(
      0,
      (double sum, _SelectedFoodLine line) =>
          sum + (line.variant.price * line.quantity),
    );
  }

  int get _itemCount {
    return _selected.values.fold<int>(
      0,
      (int sum, _SelectedFoodLine line) => sum + line.quantity,
    );
  }

  void _toggleItem(FoodMenuItem item) {
    setState(() {
      if (_selected.containsKey(item.id)) {
        _selected.remove(item.id);
      } else {
        _selected[item.id] = _SelectedFoodLine(
          item: item,
          variant: item.defaultVariant,
          quantity: 1,
        );
      }
    });
  }

  void _setQuantity(FoodMenuItem item, int quantity) {
    setState(() {
      if (quantity <= 0) {
        _selected.remove(item.id);
        return;
      }

      final _SelectedFoodLine current = _selected[item.id] ??
          _SelectedFoodLine(
            item: item,
            variant: item.defaultVariant,
            quantity: 1,
          );
      _selected[item.id] = current.copyWith(quantity: quantity);
    });
  }

  void _setVariant(FoodMenuItem item, FoodVariant variant) {
    final _SelectedFoodLine? current = _selected[item.id];
    if (current == null) return;
    setState(() {
      _selected[item.id] = current.copyWith(variant: variant);
    });
  }

  Future<void> _saveOrder(FoodOrderProvider provider) async {
    if (_selected.isEmpty || provider.isSaving || _printQueueBusy) return;

    final String? currentUserId = widget.controller.currentUser?.id;
    final int? userId = int.tryParse(currentUserId ?? '');
    if (userId == null) {
      showGlassSnackBar(
        context,
        'Login user missing. Please sign in again.',
        error: true,
      );
      return;
    }

    final DateTime now = DateTime.now();
    // Snapshot cart in MENU order before clearing / async work.
    final List<_SelectedFoodLine> cartLines = _linesInMenuOrder(provider);
    final Map<String, dynamic> payload = <String, dynamic>{
      'orders': <Map<String, dynamic>>[
        <String, dynamic>{
          'order_date': _formatDate(now),
          'order_time': _formatTime(now),
          'marge_order_id': now.microsecondsSinceEpoch.toString(),
          'user_by': userId,
          'total_amount': _total,
          'paid_amount': _total,
          'sub': cartLines
              .map(
                (_SelectedFoodLine line) => <String, dynamic>{
                  'product_id': int.tryParse(line.item.id) ?? 0,
                  'varient_id': int.tryParse(line.variant.id) ?? 0,
                  'quantity': line.quantity,
                  'price': line.variant.price,
                },
              )
              .toList(),
        },
      ],
    };

    setState(() => _printQueueBusy = true);

    try {
      // Offline-first: Hive local order always; server when LAN available.
      final FoodOrderSaveResult result = await provider.saveOrder(payload);
      if (!mounted) return;

      final RemoteSavedOrder? first =
          result.remoteOrders.isEmpty ? null : result.remoteOrders.first;
      final OrderRecord localOrder = _buildLocalOrder(
        savedOrder: first,
        createdAt: now,
        offlineId: result.localOrderId,
        lines: cartLines,
      );
      widget.controller.addPlacedOrder(localOrder);

      final String summary;
      if (result.queuedOffline) {
        summary =
            'Order saved offline (Hive). Will sync when LAN is back.';
      } else if (first == null) {
        summary = 'Order saved successfully.';
      } else {
        summary =
            'Order ${first.saleInvoice} saved. Token ${first.tokenNo}.';
      }

      // Keep cart until print finishes — then clear (single-order queue).
      setState(() => _lastSavedSummary = summary);
      showGlassSnackBar(context, summary);

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext dialogContext) => PrintDialog(
          order: localOrder,
          // Ticket Booking: 1 ticket → 1 receipt, 3 → 3, 4 → 4.
          oneSlipPerTicket: widget.ticketsMode,
        ),
      );

      if (!mounted) return;
      setState(() {
        _selected.clear();
        _printQueueBusy = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _printQueueBusy = false);
      showGlassSnackBar(
        context,
        _readableError(error),
        error: true,
        duration: const Duration(seconds: 5),
      );
    }
  }

  /// Cart lines sorted by live menu / category sequence (not tap order).
  List<_SelectedFoodLine> _linesInMenuOrder(FoodOrderProvider provider) {
    final List<FoodMenuItem> menu = provider.items;
    final List<_SelectedFoodLine> lines = _selected.values.toList()
      ..sort((_SelectedFoodLine a, _SelectedFoodLine b) {
        final int ia = menu.indexWhere((FoodMenuItem m) => m.id == a.item.id);
        final int ib = menu.indexWhere((FoodMenuItem m) => m.id == b.item.id);
        if (ia >= 0 && ib >= 0 && ia != ib) return ia.compareTo(ib);
        final int ca = provider.categories
            .indexWhere((ItemCategory c) => c.id == a.item.categoryId);
        final int cb = provider.categories
            .indexWhere((ItemCategory c) => c.id == b.item.categoryId);
        if (ca != cb) return ca.compareTo(cb);
        return a.item.title.compareTo(b.item.title);
      });
    return lines;
  }

  String _readableError(Object error) {
    final String message = error.toString();
    return message.startsWith('Exception: ')
        ? message.substring('Exception: '.length)
        : message;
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

  OrderRecord _buildLocalOrder({
    required RemoteSavedOrder? savedOrder,
    required DateTime createdAt,
    required List<_SelectedFoodLine> lines,
    String? offlineId,
  }) {
    final String orderId = savedOrder != null
        ? _buildOrderId(savedOrder, createdAt)
        : (offlineId != null && offlineId.isNotEmpty
            ? 'OFF-$offlineId'
            : _buildOrderId(null, createdAt));

    final int ticketCount = lines.fold<int>(
      0,
      (int sum, _SelectedFoodLine line) => sum + line.quantity,
    );
    final String branchId = widget.controller.currentBranchId;
    final List<AllocatedTicketNumber> numbers =
        widget.controller.allocateBranchTicketNumbers(
      branchId: branchId,
      count: ticketCount,
    );

    int ticketCursor = 0;
    final List<TicketRecord> tickets = <TicketRecord>[];
    for (final _SelectedFoodLine line in lines) {
      for (int i = 0; i < line.quantity; i++) {
        final AllocatedTicketNumber allocated = numbers[ticketCursor];
        ticketCursor++;
        tickets.add(
          TicketRecord(
            ticketId: allocated.ticketId,
            rideName: '${line.item.title} (${line.variant.title})',
            visitorNumber: tickets.length + 1,
            kind: TicketKind.adult,
            date: createdAt,
            timeSlot: _formatTime(createdAt),
            price: line.variant.price,
            status: TicketStatus.valid,
            branchId: branchId,
            sequenceNo: allocated.sequenceNo,
          ),
        );
      }
    }

    return OrderRecord(
      orderId: orderId,
      branchId: branchId,
      branchName: widget.controller.currentBranch.name,
      userId: widget.controller.currentUser?.id ?? '',
      userName: widget.controller.operatorName,
      createdAt: createdAt,
      paymentMethod: PaymentMethod.cash,
      lines: lines
          .map(
            (_SelectedFoodLine line) => OrderLine(
              itemId: line.item.id,
              itemName: '${line.item.title} (${line.variant.title})',
              categoryId: line.item.categoryId,
              unitPrice: line.variant.price,
              quantity: line.quantity,
            ),
          )
          .toList(),
      tickets: tickets,
      total: lines.fold<double>(
        0,
        (double sum, _SelectedFoodLine line) => sum + line.lineTotal,
      ),
    );
  }

  String _buildOrderId(RemoteSavedOrder? savedOrder, DateTime createdAt) {
    if (savedOrder == null) {
      return 'ORD-${createdAt.millisecondsSinceEpoch}';
    }
    if (savedOrder.saleInvoice.isNotEmpty) {
      return 'ORD-${savedOrder.saleInvoice}';
    }
    if (savedOrder.orderId.isNotEmpty) {
      return 'ORD-${savedOrder.orderId}';
    }
    return 'ORD-${createdAt.millisecondsSinceEpoch}';
  }

  Color _categoryAccent(FoodOrderProvider provider, String categoryId) {
    final ItemCategory? category =
        provider.categories.cast<ItemCategory?>().firstWhere(
              (ItemCategory? item) => item?.id == categoryId,
              orElse: () => null,
            );
    return category?.accent ?? const Color(0xFF2ED47A);
  }

  @override
  Widget build(BuildContext context) {
    final FoodOrderProvider provider = context.watch<FoodOrderProvider>();
    final List<FoodMenuItem> items = _filteredItems(provider);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool stacked = constraints.maxWidth < 980;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(flex: 5, child: _buildCatalog(provider, items, stacked)),
            if (!stacked) const SizedBox(width: 12),
            if (!stacked)
              SizedBox(
                width: 380,
                child: _buildCartPanel(provider, compact: false),
              ),
          ],
        );
      },
    );
  }

  Widget _buildCatalog(
    FoodOrderProvider provider,
    List<FoodMenuItem> items,
    bool stacked,
  ) {
    return GlassPane(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _search,
                  onChanged: (String value) {
                    setState(() => _searchQuery = value.trim());
                  },
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: _showTickets
                        ? 'Search ticket item'
                        : 'Search food item',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: alpha(const Color(0xFF2ED47A), 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${items.length} items',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Refresh items',
                onPressed: provider.isLoading
                    ? null
                    : () => provider.load(force: true),
                icon: provider.isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _categoryChips(provider),
          if (provider.error != null) ...<Widget>[
            const SizedBox(height: 10),
            _StatusBanner(
              icon: Icons.error_outline,
              message: provider.error!,
              accent: const Color(0xFFFF8B8B),
            ),
          ],
          const SizedBox(height: 10),
          Expanded(
            child: provider.isLoading && provider.items.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : items.isEmpty
                    ? _buildEmptyState(provider)
                    : _buildItemGrid(provider, items),
          ),
          if (stacked) ...<Widget>[
            const SizedBox(height: 10),
            SizedBox(
              height: 300,
              child: _buildCartPanel(provider, compact: true),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState(FoodOrderProvider provider) {
    final String message = provider.items.isEmpty
        ? 'No food items loaded yet.'
        : 'No items match your search.';
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.fastfood_outlined,
            size: 34,
            color: AppUi.muted(context),
          ),
          const SizedBox(height: 10),
          Text(
            message,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppUi.ink(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryChips(FoodOrderProvider provider) {
    final List<ItemCategory> tabCategories = provider.categories.where((ItemCategory cat) {
      return provider.items.any((FoodMenuItem item) => item.categoryId == cat.id && item.isTicket == _showTickets);
    }).toList();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          _catChip(
            label: 'All',
            selected: _categoryFilter == null,
            onTap: () => setState(() => _categoryFilter = null),
          ),
          const SizedBox(width: 6),
          ...tabCategories.map(
            (ItemCategory category) => Padding(
              padding: const EdgeInsets.only(right: 6),
              child: _catChip(
                label: category.name,
                selected: _categoryFilter == category.id,
                color: category.accent,
                onTap: () => setState(() => _categoryFilter = category.id),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _catChip({
    required String label,
    required bool selected,
    Color? color,
    required VoidCallback onTap,
  }) {
    final Color accent = color ?? const Color(0xFF2ED47A);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: selected ? alpha(accent, 0.24) : AppUi.fillStrong(context),
          border: Border.all(
            color: selected ? accent : AppUi.border(context),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildItemGrid(
    FoodOrderProvider provider,
    List<FoodMenuItem> items,
  ) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int columns = constraints.maxWidth >= 900
            ? 6
            : (constraints.maxWidth / 175).floor().clamp(2, 5);
        return GridView.builder(
          padding: const EdgeInsets.only(bottom: 8),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.92,
          ),
          itemCount: items.length,
          itemBuilder: (BuildContext context, int index) {
            final FoodMenuItem item = items[index];
            return _OrderMenuTile(
              item: item,
              accent: _categoryAccent(provider, item.categoryId),
              quantity: _qty(item.id),
              onToggle: () => _toggleItem(item),
            );
          },
        );
      },
    );
  }

  Widget _buildCartPanel(
    FoodOrderProvider provider, {
    required bool compact,
  }) {
    final List<_SelectedFoodLine> lines = _linesInMenuOrder(provider);

    return GlassPane(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            compact ? 'Selected Items' : 'Current Order',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            _itemCount == 0
                ? 'Select food items from the list.'
                : '$_itemCount item${_itemCount == 1 ? '' : 's'} selected',
            style: TextStyle(color: AppUi.muted(context)),
          ),
          if (_lastSavedSummary != null) ...<Widget>[
            const SizedBox(height: 10),
            _StatusBanner(
              icon: Icons.check_circle_outline,
              message: _lastSavedSummary!,
              accent: const Color(0xFF2ED47A),
            ),
          ],
          const SizedBox(height: 12),
          Expanded(
            child: lines.isEmpty
                ? Center(
                    child: Text(
                      'Selected items yahan show hongay.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppUi.muted(context)),
                    ),
                  )
                : ListView.separated(
                    itemCount: lines.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (BuildContext context, int index) {
                      final _SelectedFoodLine line = lines[index];
                      return _SelectedFoodCard(
                        line: line,
                        onRemove: () => _setQuantity(line.item, 0),
                        onIncrease: () =>
                            _setQuantity(line.item, line.quantity + 1),
                        onDecrease: () =>
                            _setQuantity(line.item, line.quantity - 1),
                        onSetQuantity: (int value) =>
                            _setQuantity(line.item, value),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 12),
          const Divider(),
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Total',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                'PKR ${_total.toStringAsFixed(0)}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF2ED47A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GlassButton(
            label: _itemCount == 0 ? 'Save Order' : 'Save Order ($_itemCount)',
            icon: Icons.save_alt_outlined,
            expand: true,
            loading: provider.isSaving,
            onPressed: (_selected.isEmpty || _printQueueBusy)
                ? null
                : () => _saveOrder(provider),
          ),
        ],
      ),
    );
  }
}

class _OrderMenuTile extends StatelessWidget {
  const _OrderMenuTile({
    required this.item,
    required this.accent,
    required this.quantity,
    required this.onToggle,
  });

  final FoodMenuItem item;
  final Color accent;
  final int quantity;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final bool selected = quantity > 0;
    return InkWell(
      onTap: onToggle,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: alpha(accent, selected ? 0.22 : 0.10),
          border: Border.all(
            width: selected ? 2 : 1,
            color: selected ? accent : AppUi.border(context),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(17),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    item.hasImage
                        ? Image.network(
                            item.imageUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                _fallbackImage(context),
                          )
                        : _fallbackImage(context),
                    if (selected)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '×$quantity',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(7, 6, 7, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      color: AppUi.muted(context),
                      height: 1,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'PKR ${item.defaultVariant.price.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fallbackImage(BuildContext context) {
    return Container(
      color: AppUi.fill(context),
      alignment: Alignment.center,
      child: Icon(
        Icons.fastfood_outlined,
        size: 36,
        color: AppUi.muted(context),
      ),
    );
  }
}

class _QuantityField extends StatefulWidget {
  const _QuantityField({
    required this.quantity,
    required this.accent,
    required this.onChanged,
  });

  final int quantity;
  final Color accent;
  final ValueChanged<int> onChanged;

  @override
  State<_QuantityField> createState() => _QuantityFieldState();
}

class _QuantityFieldState extends State<_QuantityField> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.quantity.toString());
    _focusNode = FocusNode()
      ..addListener(() {
        if (_focusNode.hasFocus) {
          _controller.selection = TextSelection(
            baseOffset: 0,
            extentOffset: _controller.text.length,
          );
        } else {
          _commit();
        }
      });
  }

  @override
  void didUpdateWidget(covariant _QuantityField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.quantity != widget.quantity && !_focusNode.hasFocus) {
      _controller.text = widget.quantity.toString();
    }
  }

  void _commit() {
    final String raw = _controller.text.trim();
    if (raw.isEmpty) return;
    final int? parsed = int.tryParse(raw);
    if (parsed == null) return;
    widget.onChanged(parsed);
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      focusNode: _focusNode,
      keyboardType: TextInputType.number,
      inputFormatters: <TextInputFormatter>[
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(4),
      ],
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w800,
        height: 1.1,
        color: AppUi.ink(context),
      ),
      decoration: InputDecoration(
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        filled: true,
        fillColor: AppUi.fill(context),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: AppUi.border(context)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: widget.accent, width: 1.2),
        ),
      ),
      onSubmitted: (_) => _commit(),
    );
  }
}

class _SelectedFoodCard extends StatelessWidget {
  const _SelectedFoodCard({
    required this.line,
    required this.onRemove,
    required this.onIncrease,
    required this.onDecrease,
    required this.onSetQuantity,
  });

  final _SelectedFoodLine line;
  final VoidCallback onRemove;
  final VoidCallback onIncrease;
  final VoidCallback onDecrease;
  final ValueChanged<int> onSetQuantity;

  @override
  Widget build(BuildContext context) {
    const Color accent = Color(0xFF2ED47A);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 6, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: AppUi.fillStrong(context),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 40,
              height: 40,
              child: line.item.hasImage
                  ? Image.network(
                      line.item.imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _cartFallback(context),
                    )
                  : _cartFallback(context),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  line.item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'PKR ${line.lineTotal.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: accent,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              SizedBox(
                width: 28,
                height: 28,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 28,
                    height: 28,
                  ),
                  onPressed: onRemove,
                  icon: const Icon(Icons.close, size: 16),
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _RoundIconButton(
                    icon: Icons.remove,
                    size: 26,
                    onTap: onDecrease,
                  ),
                  const SizedBox(width: 4),
                  SizedBox(
                    width: 44,
                    height: 26,
                    child: _QuantityField(
                      quantity: line.quantity,
                      accent: accent,
                      onChanged: onSetQuantity,
                    ),
                  ),
                  const SizedBox(width: 4),
                  _RoundIconButton(
                    icon: Icons.add,
                    size: 26,
                    onTap: onIncrease,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cartFallback(BuildContext context) {
    return Container(
      color: AppUi.fillStrong(context),
      alignment: Alignment.center,
      child: Icon(
        Icons.fastfood_outlined,
        size: 18,
        color: AppUi.muted(context),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.icon,
    required this.onTap,
    this.size = 30,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: alpha(Colors.black, 0.14),
          border: Border.all(color: AppUi.border(context)),
        ),
        child: Icon(icon, size: size * 0.45),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.icon,
    required this.message,
    required this.accent,
  });

  final IconData icon;
  final String message;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: alpha(accent, 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: alpha(accent, 0.35)),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: AppUi.ink(context),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectedFoodLine {
  const _SelectedFoodLine({
    required this.item,
    required this.variant,
    required this.quantity,
  });

  final FoodMenuItem item;
  final FoodVariant variant;
  final int quantity;

  double get lineTotal => variant.price * quantity;

  _SelectedFoodLine copyWith({
    FoodMenuItem? item,
    FoodVariant? variant,
    int? quantity,
  }) {
    return _SelectedFoodLine(
      item: item ?? this.item,
      variant: variant ?? this.variant,
      quantity: quantity ?? this.quantity,
    );
  }
}

import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../core/widgets/glass_button.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/app_enums.dart';
import '../../models/booking_draft.dart';
import '../../models/booking_record.dart';
import '../../models/ride_info.dart';
import '../../providers/app_controller.dart';
import '../printer/legacy_print_dialog.dart';

/// POS-style ride booking — multi-ride cart, one receipt slip per ticket.
class BookingScreen extends StatefulWidget {
  const BookingScreen({
    super.key,
    required this.controller,
    required this.compact,
  });

  final AppController controller;
  final bool compact;

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  /// rideId → ticket counts for that ride.
  final Map<String, _CartLine> _cart = <String, _CartLine>{};
  String? _activeRideId;
  String _timeSlot = '04:00 PM';
  PaymentMethod _paymentMethod = PaymentMethod.cash;
  final DateTime _date = DateTime.now();
  final TextEditingController _customerController = TextEditingController();
  final TextEditingController _couponController = TextEditingController();
  final TextEditingController _search = TextEditingController();
  String _searchQuery = '';
  String? _categoryFilter;

  static const List<String> _slots = <String>[
    '10:00 AM',
    '01:00 PM',
    '04:00 PM',
    '07:00 PM',
  ];

  @override
  void dispose() {
    _customerController.dispose();
    _couponController.dispose();
    _search.dispose();
    super.dispose();
  }

  RideInfo? get _activeRide =>
      _activeRideId == null ? null : _rideById(_activeRideId!);

  _CartLine? get _activeLine =>
      _activeRideId == null ? null : _cart[_activeRideId!];

  List<String> get _categories {
    return widget.controller.rides
        .map((RideInfo r) => r.category)
        .toSet()
        .toList()
      ..sort();
  }

  List<RideInfo> get _filteredRides {
    final String q = _searchQuery.toLowerCase();
    return widget.controller.rides.where((RideInfo ride) {
      if (_categoryFilter != null && ride.category != _categoryFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return ride.name.toLowerCase().contains(q) ||
          ride.category.toLowerCase().contains(q);
    }).toList();
  }

  List<MapEntry<String, _CartLine>> get _cartEntries =>
      _cart.entries.toList(growable: false);

  int get _ticketCount => _cart.values.fold<int>(
        0,
        (int sum, _CartLine line) => sum + line.ticketCount,
      );

  double _lineSubtotal(RideInfo ride, _CartLine line) {
    return (line.adultCount * ride.price) +
        (line.childCount * ride.price * 0.7) +
        (line.vipCount * ride.price * 1.5);
  }

  double get _subtotal {
    double sum = 0;
    for (final MapEntry<String, _CartLine> e in _cart.entries) {
      final RideInfo ride = widget.controller.rides
          .firstWhere((RideInfo r) => r.id == e.key);
      sum += _lineSubtotal(ride, e.value);
    }
    return sum;
  }

  double get _tax => _subtotal * 0.12;

  double get _discount =>
      _couponController.text.trim().toUpperCase() == 'PARK10'
          ? _subtotal * 0.10
          : 0;

  double get _total => (_subtotal + _tax - _discount).clamp(0, double.infinity);

  bool get _canBook => _cart.isNotEmpty && _ticketCount > 0;

  RideInfo? _rideById(String id) {
    for (final RideInfo r in widget.controller.rides) {
      if (r.id == id) return r;
    }
    return null;
  }

  void _selectRide(RideInfo ride) {
    if (ride.status != RideStatus.open) return;
    setState(() {
      if (!_cart.containsKey(ride.id)) {
        _cart[ride.id] = _CartLine(adultCount: 1);
      }
      _activeRideId = ride.id;
    });
  }

  void _removeRide(String rideId) {
    setState(() {
      _cart.remove(rideId);
      if (_activeRideId == rideId) {
        _activeRideId = _cart.isEmpty ? null : _cart.keys.first;
      }
    });
  }

  void _updateActiveCounts({int? adult, int? child, int? vip}) {
    final String? id = _activeRideId;
    if (id == null || !_cart.containsKey(id)) return;
    setState(() {
      final _CartLine line = _cart[id]!;
      final _CartLine next = line.copyWith(
        adultCount: adult,
        childCount: child,
        vipCount: vip,
      );
      if (next.ticketCount <= 0) {
        _cart.remove(id);
        _activeRideId = _cart.isEmpty ? null : _cart.keys.first;
      } else {
        _cart[id] = next;
      }
    });
  }

  Future<void> _completeBooking() async {
    if (!_canBook) return;

    final String customer = _customerController.text;
    final String coupon = _couponController.text;
    final List<BookingRecord> created = <BookingRecord>[];

    try {
      for (final MapEntry<String, _CartLine> e in _cartEntries) {
        final _CartLine line = e.value;
        if (line.ticketCount <= 0) continue;
        created.add(
          await widget.controller.createBooking(
            BookingDraft(
              rideId: e.key,
              customerName: customer,
              adultCount: line.adultCount,
              childCount: line.childCount,
              vipCount: line.vipCount,
              date: _date,
              timeSlot: _timeSlot,
              paymentMethod: _paymentMethod,
              couponCode: coupon,
            ),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      showGlassSnackBar(
        context,
        error.toString().replaceFirst('Exception: ', ''),
        error: true,
        duration: const Duration(seconds: 5),
      );
      return;
    }

    if (created.isEmpty) return;
    if (!mounted) return;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) => LegacyPrintDialog(
        bookings: created,
        branchName: widget.controller.currentBranch.name,
      ),
    ).then((_) {
      if (!mounted) return;
      final String ref = created.length == 1
          ? created.first.transactionId
          : '${created.length} rides · ${created.first.transactionId}';
      showGlassSnackBar(context, 'Booking complete · $ref');
      setState(() {
        _cart.clear();
        _activeRideId = null;
        _customerController.clear();
        _couponController.clear();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool stacked = constraints.maxWidth < 900 || widget.compact;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(flex: 3, child: _buildCatalog(stacked)),
            if (!stacked) const SizedBox(width: 12),
            if (!stacked)
              SizedBox(width: 360, child: _buildCheckoutPanel()),
          ],
        );
      },
    );
  }

  Widget _buildCatalog(bool stacked) {
    final List<RideInfo> rides = _filteredRides;
    return GlassPane(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.event_available_outlined, size: 22),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Booking',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
              ),
              if (_cart.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    '${_cart.length} ride${_cart.length == 1 ? '' : 's'} · $_ticketCount tix',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppUi.muted(context),
                      fontSize: 12,
                    ),
                  ),
                ),
              SizedBox(
                width: 200,
                child: TextField(
                  controller: _search,
                  onChanged: (String v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Search ride',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _categoryChips(),
          const SizedBox(height: 8),
          Expanded(
            child: rides.isEmpty
                ? Center(
                    child: Text(
                      'No rides match your filters.',
                      style: TextStyle(color: AppUi.muted(context)),
                    ),
                  )
                : LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints c) {
                      final int cols = (c.maxWidth / 180).floor().clamp(2, 5);
                      return GridView.builder(
                        padding: const EdgeInsets.only(bottom: 12, top: 4),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 1.45,
                        ),
                        itemCount: rides.length,
                        itemBuilder: (BuildContext ctx, int i) {
                          final RideInfo ride = rides[i];
                          final bool open = ride.status == RideStatus.open;
                          final int qty = _cart[ride.id]?.ticketCount ?? 0;
                          return _RideTile(
                            ride: ride,
                            selected: ride.id == _activeRideId,
                            inCart: qty > 0,
                            cartQty: qty,
                            enabled: open,
                            onTap: open ? () => _selectRide(ride) : null,
                          );
                        },
                      );
                    },
                  ),
          ),
          if (stacked) ...<Widget>[
            const Divider(height: 16),
            _stackedCheckoutSummary(),
          ],
        ],
      ),
    );
  }

  Widget _categoryChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          _chip(
            label: 'All',
            selected: _categoryFilter == null,
            onTap: () => setState(() => _categoryFilter = null),
          ),
          const SizedBox(width: 6),
          ..._categories.map(
            (String cat) => Padding(
              padding: const EdgeInsets.only(right: 6),
              child: _chip(
                label: cat,
                selected: _categoryFilter == cat,
                onTap: () => setState(() => _categoryFilter = cat),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: selected
              ? alpha(const Color(0xFF2ED47A), 0.24)
              : AppUi.fillStrong(context),
          border: Border.all(
            color: selected
                ? const Color(0xFF2ED47A)
                : AppUi.border(context),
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

  Widget _stackedCheckoutSummary() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_activeLine != null) _ticketSteppers(compact: true),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  _cart.isEmpty
                      ? 'Tap rides to add'
                      : '$_ticketCount tickets · ${_cart.length} rides · PKR ${_total.toStringAsFixed(0)}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              GlassButton(
                label: 'Checkout',
                icon: Icons.arrow_forward,
                compact: true,
                onPressed: _canBook
                    ? () => showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (BuildContext ctx) => Padding(
                            padding: EdgeInsets.only(
                              bottom: MediaQuery.viewInsetsOf(ctx).bottom,
                            ),
                            child: SizedBox(
                              height: MediaQuery.sizeOf(ctx).height * 0.82,
                              child: _buildCheckoutPanel(),
                            ),
                          ),
                        )
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCheckoutPanel() {
    final RideInfo? ride = _activeRide;
    final _CartLine? line = _activeLine;

    return GlassPane(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            'Complete Booking',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            _cart.isEmpty
                ? 'Tap open rides to add multiple bookings'
                : '${_cart.length} ride${_cart.length == 1 ? '' : 's'} · $_ticketCount tickets',
            style: TextStyle(
              color: AppUi.muted(context),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (_cart.isNotEmpty) ...<Widget>[
                    _cartList(),
                    const SizedBox(height: 12),
                  ],
                  if (ride != null && line != null) ...<Widget>[
                    Text(
                      'Tickets · ${ride.name}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    _ticketSteppers(),
                    const SizedBox(height: 12),
                  ],
                  GlassTextField(
                    controller: _customerController,
                    label: 'Customer Name',
                    icon: Icons.badge_outlined,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: InfoPill(
                          icon: Icons.calendar_today_outlined,
                          label: formatShortDate(_date),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: _slotDropdown()),
                    ],
                  ),
                  const SizedBox(height: 12),
                  GlassTextField(
                    controller: _couponController,
                    label: 'Coupon (PARK10)',
                    icon: Icons.local_offer_outlined,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 14),
                  _paymentSelector(),
                  const SizedBox(height: 16),
                  SummaryRow(label: 'Subtotal', value: _subtotal),
                  SummaryRow(label: 'Tax (12%)', value: _tax),
                  if (_discount > 0)
                    SummaryRow(label: 'Discount', value: -_discount),
                  const Divider(height: 22),
                  Row(
                    children: <Widget>[
                      const Expanded(
                        child: Text(
                          'Total',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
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
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          GlassButton(
            label: !_canBook
                ? 'Complete Booking'
                : 'Book & Print $_ticketCount',
            icon: Icons.print_outlined,
            expand: true,
            onPressed: _canBook ? _completeBooking : null,
          ),
        ],
      ),
    );
  }

  Widget _cartList() {
    return Column(
      children: _cartEntries.map((MapEntry<String, _CartLine> e) {
        final RideInfo? ride = _rideById(e.key);
        if (ride == null) return const SizedBox.shrink();
        final bool active = e.key == _activeRideId;
        final double lineTotal = _lineSubtotal(ride, e.value);
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: InkWell(
            onTap: () => setState(() => _activeRideId = e.key),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: active
                    ? alpha(const Color(0xFF2ED47A), 0.14)
                    : AppUi.fill(context),
                border: Border.all(
                  color: active
                      ? const Color(0xFF2ED47A)
                      : AppUi.border(context),
                ),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          ride.name,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          '${e.value.ticketCount} tickets · PKR ${lineTotal.toStringAsFixed(0)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppUi.muted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove',
                    onPressed: () => _removeRide(e.key),
                    icon: const Icon(Icons.close, size: 18),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _ticketSteppers({bool compact = false}) {
    final _CartLine line = _activeLine ?? const _CartLine();
    return Column(
      children: <Widget>[
        StepperRow(
          label: compact ? 'Adults' : 'Adult Tickets',
          count: line.adultCount,
          onChanged: (int v) => _updateActiveCounts(adult: v),
        ),
        StepperRow(
          label: compact ? 'Children' : 'Child Tickets',
          count: line.childCount,
          onChanged: (int v) => _updateActiveCounts(child: v),
        ),
        StepperRow(
          label: compact ? 'VIP' : 'VIP Tickets',
          count: line.vipCount,
          onChanged: (int v) => _updateActiveCounts(vip: v),
        ),
      ],
    );
  }

  Widget _slotDropdown() {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return DropdownButtonFormField<String>(
      value: _timeSlot,
      dropdownColor: isDark ? const Color(0xFF29505A) : const Color(0xFFE8F6F7),
      decoration: _fieldDecoration(context, 'Time Slot'),
      items: _slots
          .map(
            (String slot) => DropdownMenuItem<String>(
              value: slot,
              child: Text(slot, style: const TextStyle(fontSize: 13)),
            ),
          )
          .toList(),
      onChanged: (String? value) {
        if (value != null) setState(() => _timeSlot = value);
      },
    );
  }

  Widget _paymentSelector() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: PaymentMethod.values.map((PaymentMethod method) {
        final bool selected = _paymentMethod == method;
        return InkWell(
          onTap: () => setState(() => _paymentMethod = method),
          borderRadius: BorderRadius.circular(999),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              color: selected
                  ? alpha(const Color(0xFF2ED47A), 0.24)
                  : AppUi.fillStrong(context),
              border: Border.all(
                color: selected
                    ? const Color(0xFF2ED47A)
                    : AppUi.border(context),
              ),
            ),
            child: Text(
              method.label,
              style: TextStyle(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _CartLine {
  const _CartLine({
    this.adultCount = 0,
    this.childCount = 0,
    this.vipCount = 0,
  });

  final int adultCount;
  final int childCount;
  final int vipCount;

  int get ticketCount => adultCount + childCount + vipCount;

  _CartLine copyWith({int? adultCount, int? childCount, int? vipCount}) {
    return _CartLine(
      adultCount: adultCount ?? this.adultCount,
      childCount: childCount ?? this.childCount,
      vipCount: vipCount ?? this.vipCount,
    );
  }
}

class _RideTile extends StatelessWidget {
  const _RideTile({
    required this.ride,
    required this.selected,
    required this.inCart,
    required this.cartQty,
    required this.enabled,
    required this.onTap,
  });

  final RideInfo ride;
  final bool selected;
  final bool inCart;
  final int cartQty;
  final bool enabled;
  final VoidCallback? onTap;

  Color get _statusColor {
    return switch (ride.status) {
      RideStatus.open => const Color(0xFF2ED47A),
      RideStatus.closed => const Color(0xFFFF6B6B),
      RideStatus.maintenance => const Color(0xFFFFB155),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: alpha(ride.accent, selected || inCart ? 0.28 : 0.12),
            border: Border.all(
              width: selected ? 2 : 1,
              color: selected
                  ? ride.accent
                  : inCart
                      ? const Color(0xFF2ED47A)
                      : AppUi.border(context),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    selected || inCart
                        ? Icons.check_circle
                        : Icons.attractions_outlined,
                    size: 18,
                    color: selected || inCart ? ride.accent : null,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      ride.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (cartQty > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        color: const Color(0xFF2ED47A),
                      ),
                      child: Text(
                        '$cartQty',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                ride.category,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: AppUi.muted(context),
                ),
              ),
              const Spacer(),
              Row(
                children: <Widget>[
                  Text(
                    'PKR ${ride.price.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: alpha(_statusColor, 0.18),
                      border: Border.all(color: alpha(_statusColor, 0.4)),
                    ),
                    child: Text(
                      ride.status.label,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: _statusColor,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

InputDecoration _fieldDecoration(BuildContext context, String label) {
  return InputDecoration(
    labelText: label,
    isDense: true,
    filled: true,
    fillColor: AppUi.fillStrong(context),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: AppUi.border(context)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Color(0xFF2ED47A)),
    ),
  );
}

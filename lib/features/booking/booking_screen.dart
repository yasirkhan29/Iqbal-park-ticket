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

/// POS-style ride booking — matches Order / Park Tickets glass layout.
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
  String? _selectedRideId;
  int _adultCount = 1;
  int _childCount = 0;
  int _vipCount = 0;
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

  RideInfo? get _selectedRide {
    if (_selectedRideId == null) return null;
    return widget.controller.rides
        .firstWhere((RideInfo ride) => ride.id == _selectedRideId);
  }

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

  int get _ticketCount => _adultCount + _childCount + _vipCount;

  double get _subtotal {
    final RideInfo? ride = _selectedRide;
    if (ride == null) return 0;
    return (_adultCount * ride.price) +
        (_childCount * ride.price * 0.7) +
        (_vipCount * ride.price * 1.5);
  }

  double get _tax => _subtotal * 0.12;

  double get _discount =>
      _couponController.text.trim().toUpperCase() == 'PARK10'
          ? _subtotal * 0.10
          : 0;

  double get _total => (_subtotal + _tax - _discount).clamp(0, double.infinity);

  bool get _canBook =>
      _selectedRide != null &&
      _selectedRide!.status == RideStatus.open &&
      _ticketCount > 0;

  void _completeBooking() {
    if (!_canBook) return;
    final BookingRecord booking = widget.controller.createBooking(
      BookingDraft(
        rideId: _selectedRide!.id,
        customerName: _customerController.text,
        adultCount: _adultCount,
        childCount: _childCount,
        vipCount: _vipCount,
        date: _date,
        timeSlot: _timeSlot,
        paymentMethod: _paymentMethod,
        couponCode: _couponController.text,
      ),
    );
    showDialog<void>(
      context: context,
      builder: (BuildContext context) => LegacyPrintDialog(booking: booking),
    ).then((_) {
      if (!mounted) return;
      showGlassSnackBar(context, 'Booking complete · ${booking.transactionId}');
      setState(() {
        _adultCount = 1;
        _childCount = 0;
        _vipCount = 0;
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
                      style: TextStyle(color: alpha(Colors.white, 0.7)),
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
                          return _RideTile(
                            ride: ride,
                            selected: ride.id == _selectedRideId,
                            enabled: open,
                            onTap: open
                                ? () => setState(() => _selectedRideId = ride.id)
                                : null,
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
              : alpha(Colors.white, 0.10),
          border: Border.all(
            color: selected
                ? const Color(0xFF2ED47A)
                : alpha(Colors.white, 0.20),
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
          _ticketSteppers(compact: true),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  _selectedRide == null
                      ? 'Select a ride'
                      : '$_ticketCount tickets · PKR ${_total.toStringAsFixed(0)}',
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
    final RideInfo? ride = _selectedRide;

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
            ride == null
                ? 'Choose an open ride from the left'
                : '${ride.name} · PKR ${ride.price.toStringAsFixed(0)}',
            style: TextStyle(
              color: alpha(Colors.white, 0.72),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _ticketSteppers(),
                  const SizedBox(height: 12),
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
                  if (ride != null) ...<Widget>[
                    _metaRow(Icons.groups_outlined, 'Capacity ${ride.capacity}'),
                    _metaRow(
                      Icons.schedule_outlined,
                      '${ride.durationMinutes} min · ${ride.category}',
                    ),
                    const SizedBox(height: 10),
                  ],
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
            label: _ticketCount == 0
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

  Widget _metaRow(IconData icon, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 16, color: alpha(Colors.white, 0.7)),
          const SizedBox(width: 8),
          Text(label, style: TextStyle(color: alpha(Colors.white, 0.78))),
        ],
      ),
    );
  }

  Widget _ticketSteppers({bool compact = false}) {
    return Column(
      children: <Widget>[
        StepperRow(
          label: compact ? 'Adults' : 'Adult Tickets',
          count: _adultCount,
          onChanged: (int v) => setState(() => _adultCount = v),
        ),
        StepperRow(
          label: compact ? 'Children' : 'Child Tickets',
          count: _childCount,
          onChanged: (int v) => setState(() => _childCount = v),
        ),
        StepperRow(
          label: compact ? 'VIP' : 'VIP Tickets',
          count: _vipCount,
          onChanged: (int v) => setState(() => _vipCount = v),
        ),
      ],
    );
  }

  Widget _slotDropdown() {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return DropdownButtonFormField<String>(
      value: _timeSlot,
      dropdownColor: isDark ? const Color(0xFF29505A) : const Color(0xFFE8F6F7),
      decoration: _fieldDecoration('Time Slot'),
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
                  : alpha(Colors.white, 0.10),
              border: Border.all(
                color: selected
                    ? const Color(0xFF2ED47A)
                    : alpha(Colors.white, 0.20),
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

class _RideTile extends StatelessWidget {
  const _RideTile({
    required this.ride,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final RideInfo ride;
  final bool selected;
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
            color: alpha(ride.accent, selected ? 0.28 : 0.12),
            border: Border.all(
              width: selected ? 2 : 1,
              color: selected ? ride.accent : alpha(Colors.white, 0.22),
            ),
            boxShadow: selected
                ? <BoxShadow>[
                    BoxShadow(
                      color: alpha(ride.accent, 0.28),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    selected ? Icons.check_circle : Icons.attractions_outlined,
                    size: 18,
                    color: selected ? ride.accent : null,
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
                ],
              ),
              const SizedBox(height: 6),
              Text(
                ride.category,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: alpha(Colors.white, 0.72),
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

InputDecoration _fieldDecoration(String label) {
  return InputDecoration(
    labelText: label,
    isDense: true,
    filled: true,
    fillColor: alpha(Colors.white, 0.08),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: alpha(Colors.white, 0.18)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Color(0xFF2ED47A)),
    ),
  );
}

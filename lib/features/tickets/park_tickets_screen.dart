import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../core/widgets/glass_button.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/app_enums.dart';
import '../../models/booking_record.dart';
import '../../models/park_ticket_package.dart';
import '../../providers/app_controller.dart';
import '../printer/legacy_print_dialog.dart';

/// POS-style park entry ticketing — matches Order screen density and glass UI.
class ParkTicketsScreen extends StatefulWidget {
  const ParkTicketsScreen({
    super.key,
    required this.controller,
    required this.compact,
  });

  final AppController controller;
  final bool compact;

  @override
  State<ParkTicketsScreen> createState() => _ParkTicketsScreenState();
}

class _ParkTicketsScreenState extends State<ParkTicketsScreen> {
  String? _selectedPackageId;
  int _adultCount = 1;
  int _childCount = 0;
  int _vipCount = 0;
  String _timeSlot = '10:00 AM';
  PaymentMethod _paymentMethod = PaymentMethod.cash;
  final DateTime _date = DateTime.now();
  final TextEditingController _customerController = TextEditingController();
  final TextEditingController _couponController = TextEditingController();
  final TextEditingController _search = TextEditingController();
  String _searchQuery = '';

  static const List<String> _slots = <String>[
    '10:00 AM',
    '12:00 PM',
    '03:00 PM',
    '06:00 PM',
  ];

  @override
  void dispose() {
    _customerController.dispose();
    _couponController.dispose();
    _search.dispose();
    super.dispose();
  }

  ParkTicketPackage? get _selectedPackage {
    if (_selectedPackageId == null) return null;
    return widget.controller.parkTicketPackages.firstWhere(
      (ParkTicketPackage item) => item.id == _selectedPackageId,
    );
  }

  List<ParkTicketPackage> get _filteredPackages {
    final String q = _searchQuery.toLowerCase();
    return widget.controller.parkTicketPackages.where((ParkTicketPackage p) {
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.description.toLowerCase().contains(q);
    }).toList();
  }

  int get _guestCount => _adultCount + _childCount + _vipCount;

  double get _subtotal {
    final ParkTicketPackage? package = _selectedPackage;
    if (package == null) return 0;
    return (_adultCount * package.price) +
        (_childCount * package.price * 0.7) +
        (_vipCount * package.price * 1.5);
  }

  double get _tax => _subtotal * 0.10;

  double get _discount =>
      _couponController.text.trim().toUpperCase() == 'PARK10'
          ? _subtotal * 0.10
          : 0;

  double get _total => (_subtotal + _tax - _discount).clamp(0, double.infinity);

  bool get _canIssue => _selectedPackage != null && _guestCount > 0;

  Future<void> _issueTickets() async {
    if (!_canIssue) return;
    late final BookingRecord booking;
    try {
      booking = await widget.controller.createParkTicketBooking(
        package: _selectedPackage!,
        customerName: _customerController.text,
        adultCount: _adultCount,
        childCount: _childCount,
        vipCount: _vipCount,
        date: _date,
        timeSlot: _timeSlot,
        paymentMethod: _paymentMethod,
        couponCode: _couponController.text,
      );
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
    if (!mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) => LegacyPrintDialog.single(
        booking: booking,
        branchName: widget.controller.currentBranch.name,
      ),
    ).then((_) {
      if (!mounted) return;
      showGlassSnackBar(context, 'Park tickets issued · ${booking.transactionId}');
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
    final List<ParkTicketPackage> packages = _filteredPackages;
    return GlassPane(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.confirmation_number_outlined, size: 22),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Park Tickets',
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
                    hintText: 'Search package',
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
          const SizedBox(height: 6),
          Text(
            'Select an entry package, set guests, then issue & print.',
            style: TextStyle(color: AppUi.muted(context), fontSize: 13),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: packages.isEmpty
                ? Center(
                    child: Text(
                      'No packages match your search.',
                      style: TextStyle(color: AppUi.muted(context)),
                    ),
                  )
                : LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints c) {
                      final int cols = (c.maxWidth / 220).floor().clamp(1, 3);
                      return GridView.builder(
                        padding: const EdgeInsets.only(bottom: 12, top: 4),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 1.35,
                        ),
                        itemCount: packages.length,
                        itemBuilder: (BuildContext ctx, int i) {
                          final ParkTicketPackage package = packages[i];
                          return _PackageTile(
                            package: package,
                            selected: package.id == _selectedPackageId,
                            onTap: () => setState(
                              () => _selectedPackageId = package.id,
                            ),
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

  Widget _stackedCheckoutSummary() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _guestSteppers(compact: true),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  _selectedPackage == null
                      ? 'Select a package'
                      : '$_guestCount guests · PKR ${_total.toStringAsFixed(0)}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              GlassButton(
                label: 'Checkout',
                icon: Icons.arrow_forward,
                compact: true,
                onPressed: _canIssue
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
    final ParkTicketPackage? package = _selectedPackage;
    final List<BookingRecord> recent = _recentParkBookings();

    return GlassPane(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            'Issue Tickets',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            package == null
                ? 'Choose a package from the left'
                : package.name,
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
                  _guestSteppers(),
                  const SizedBox(height: 12),
                  GlassTextField(
                    controller: _customerController,
                    label: 'Visitor / Group Name',
                    icon: Icons.group_outlined,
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
                  SummaryRow(label: 'Tax (10%)', value: _tax),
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
                  if (recent.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 18),
                    Text(
                      'Recent sales',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppUi.muted(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...recent.map(_recentRow),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          GlassButton(
            label: _guestCount == 0
                ? 'Issue Park Tickets'
                : 'Issue & Print $_guestCount',
            icon: Icons.print_outlined,
            expand: true,
            onPressed: _canIssue ? _issueTickets : null,
          ),
        ],
      ),
    );
  }

  Widget _guestSteppers({bool compact = false}) {
    return Column(
      children: <Widget>[
        StepperRow(
          label: compact ? 'Adults' : 'Adult Entries',
          count: _adultCount,
          onChanged: (int v) => setState(() => _adultCount = v),
        ),
        StepperRow(
          label: compact ? 'Children' : 'Child Entries',
          count: _childCount,
          onChanged: (int v) => setState(() => _childCount = v),
        ),
        StepperRow(
          label: compact ? 'VIP' : 'VIP Entries',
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
      decoration: _fieldDecoration(context, 'Entry Slot'),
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

  List<BookingRecord> _recentParkBookings() {
    const Set<String> packageNames = <String>{
      'Standard Entry',
      'Family Pass',
      'VIP Access',
    };
    return widget.controller.bookings
        .where((BookingRecord item) => packageNames.contains(item.rideName))
        .take(4)
        .toList();
  }

  Widget _recentRow(BookingRecord booking) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: AppUi.fillStrong(context),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    booking.customerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    booking.rideName,
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
            Text(
              'PKR ${booking.finalAmount.toStringAsFixed(0)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _PackageTile extends StatelessWidget {
  const _PackageTile({
    required this.package,
    required this.selected,
    required this.onTap,
  });

  final ParkTicketPackage package;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: alpha(package.accent, selected ? 0.28 : 0.12),
          border: Border.all(
            width: selected ? 2 : 1,
            color: selected ? package.accent : AppUi.border(context),
          ),
          boxShadow: selected
              ? <BoxShadow>[
                  BoxShadow(
                    color: alpha(package.accent, 0.28),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                CircleAvatar(
                  radius: 16,
                  backgroundColor: alpha(package.accent, 0.28),
                  child: Icon(
                    selected
                        ? Icons.check_circle
                        : Icons.local_activity_outlined,
                    size: 18,
                    color: package.accent,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    package.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              package.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: AppUi.muted(context),
              ),
            ),
            const Spacer(),
            Row(
              children: <Widget>[
                Text(
                  'PKR ${package.price.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const Spacer(),
                if (package.inclusions.isNotEmpty)
                  Text(
                    '+${package.inclusions.length}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppUi.muted(context),
                    ),
                  ),
              ],
            ),
          ],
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

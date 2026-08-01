import 'package:flutter/material.dart';

enum AppSection {
  dashboard,
  // New flow (server-driven)
  order,
  foodPos,
  // Legacy flow (still available)
  parkTickets,
  rides,
  booking,
  verify,
  history,
  // Reference data
  items,
  categories,
  users,
  branches,
  // Reports — just above Settings
  reports,
  orderReport,
  summaryReport,
  closingReport,
  settings,
}

enum RideStatus { open, closed, maintenance }

enum TicketStatus { valid, used }

enum TicketKind { adult, child, vip }

enum PaymentMethod { cash, card, jazzCash, easyPaisa, bankTransfer }

extension RideStatusX on RideStatus {
  String get label => switch (this) {
        RideStatus.open => 'Open',
        RideStatus.closed => 'Closed',
        RideStatus.maintenance => 'Maintenance',
      };
}

extension TicketKindX on TicketKind {
  String get label => switch (this) {
        TicketKind.adult => 'Adult',
        TicketKind.child => 'Child',
        TicketKind.vip => 'VIP',
      };
}

extension PaymentMethodX on PaymentMethod {
  String get label => switch (this) {
        PaymentMethod.cash => 'Cash',
        PaymentMethod.card => 'Card',
        PaymentMethod.jazzCash => 'JazzCash',
        PaymentMethod.easyPaisa => 'EasyPaisa',
        PaymentMethod.bankTransfer => 'Bank Transfer',
      };
}

extension AppSectionX on AppSection {
  String get label => switch (this) {
        AppSection.dashboard => 'Dashboard',
        AppSection.order => 'Ticket Booking',
        AppSection.foodPos => 'Food POS',
        AppSection.orderReport => 'Order Report',
        AppSection.summaryReport => 'Summary Report',
        AppSection.closingReport => 'Closing Report',
        AppSection.parkTickets => 'Park Tickets',
        AppSection.rides => 'Rides',
        AppSection.booking => 'Booking',
        AppSection.verify => 'Verify',
        AppSection.history => 'History',
        AppSection.reports => 'Reports',
        AppSection.items => 'Items',
        AppSection.categories => 'Categories',
        AppSection.users => 'Users',
        AppSection.branches => 'Branches',
        AppSection.settings => 'Settings',
      };

  IconData get icon => switch (this) {
        AppSection.dashboard => Icons.dashboard_outlined,
        AppSection.order => Icons.confirmation_number_outlined,
        AppSection.foodPos => Icons.restaurant_menu,
        AppSection.orderReport => Icons.receipt_long_outlined,
        AppSection.summaryReport => Icons.pie_chart_outline,
        AppSection.closingReport => Icons.savings_outlined,
        AppSection.parkTickets => Icons.local_activity_outlined,
        AppSection.rides => Icons.terrain_outlined,
        AppSection.booking => Icons.confirmation_number_outlined,
        AppSection.verify => Icons.qr_code_scanner_outlined,
        AppSection.history => Icons.history_outlined,
        AppSection.reports => Icons.bar_chart_outlined,
        AppSection.items => Icons.inventory_2_outlined,
        AppSection.categories => Icons.category_outlined,
        AppSection.users => Icons.people_alt_outlined,
        AppSection.branches => Icons.store_outlined,
        AppSection.settings => Icons.settings_outlined,
      };

  /// Sections hidden from the side menu / drawer.
  bool get showInMenu => switch (this) {
        AppSection.booking ||
        AppSection.rides ||
        AppSection.verify ||
        AppSection.parkTickets ||
        AppSection.categories ||
        AppSection.branches ||
        AppSection.history =>
          false,
        _ => true,
      };

  static List<AppSection> get menuSections => AppSection.values
      .where((AppSection section) => section.showInMenu)
      .toList();
}

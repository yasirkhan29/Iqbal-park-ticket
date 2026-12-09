import 'package:flutter/material.dart';

enum AppSection {
  dashboard,
  // New flow (server-driven)
  order,
  foodPos,
  recentOrders,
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
  trialBalance,
  profitLoss,
  ticketReturn,
  operatorLog,
  backup,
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
        AppSection.recentOrders => 'Recent Orders',
        AppSection.orderReport => 'Order Report',
        AppSection.summaryReport => 'Summary Report',
        AppSection.closingReport => 'Closing Report',
        AppSection.trialBalance => 'Trial Balance',
        AppSection.profitLoss => 'Profit & Loss',
        AppSection.ticketReturn => 'Ticket Return',
        AppSection.operatorLog => 'Operator Log',
        AppSection.backup => 'Backup',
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
        AppSection.recentOrders => Icons.receipt_outlined,
        AppSection.orderReport => Icons.receipt_long_outlined,
        AppSection.summaryReport => Icons.pie_chart_outline,
        AppSection.closingReport => Icons.savings_outlined,
        AppSection.trialBalance => Icons.account_balance_outlined,
        AppSection.profitLoss => Icons.trending_up,
        AppSection.ticketReturn => Icons.undo_outlined,
        AppSection.operatorLog => Icons.manage_search_outlined,
        AppSection.backup => Icons.backup_outlined,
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
        AppSection.history ||
        AppSection.trialBalance ||
        AppSection.profitLoss =>
          false,
        _ => true,
      };

  /// API permission keys that unlock this section.
  /// Dashboard uses the same key as Summary Report.
  List<String>? get permissionKeys => switch (this) {
        AppSection.dashboard => const <String>['summary_report'],
        AppSection.order => const <String>['ticket_booking'],
        AppSection.foodPos => const <String>['food_pos'],
        AppSection.recentOrders =>
          const <String>['resent_order', 'recent_order'],
        AppSection.items => const <String>['items'],
        AppSection.users => const <String>['users'],
        AppSection.settings => const <String>['settings'],
        AppSection.reports => const <String>['reports'],
        AppSection.orderReport => const <String>['order_report'],
        AppSection.summaryReport => const <String>['summary_report'],
        AppSection.closingReport => const <String>['closing_report'],
        AppSection.trialBalance => const <String>[
            'trial_balance',
            'summary_report',
            'reports',
          ],
        AppSection.profitLoss => const <String>[
            'profit_loss',
            'summary_report',
            'reports',
          ],
        // Same gate as Order Report.
        AppSection.ticketReturn => const <String>['order_report'],
        AppSection.operatorLog => const <String>['order_report'],
        AppSection.backup => const <String>['backup', 'settings'],
        AppSection.booking => const <String>['offline_booking', 'booking'],
        // Legacy / hidden sections — no menu permission needed.
        _ => const <String>[],
      };

  static String normalizePermission(String raw) =>
      raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_');

  bool isAllowedBy(Iterable<String> permissions) {
    final List<String>? keys = permissionKeys;
    if (keys == null) return true;
    if (keys.isEmpty) return false;
    final Set<String> normalized = permissions
        .map(normalizePermission)
        .where((String p) => p.isNotEmpty)
        .toSet();
    return keys.any(normalized.contains);
  }

  static List<AppSection> get menuSections => AppSection.values
      .where((AppSection section) => section.showInMenu)
      .toList();

  /// Menu sections visible for the given user permissions.
  static List<AppSection> menuSectionsFor(Iterable<String> permissions) =>
      menuSections
          .where((AppSection section) => section.isAllowedBy(permissions))
          .toList();
}

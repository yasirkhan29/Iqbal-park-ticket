import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/widgets/lan_sync_badge.dart';
import '../core/widgets/shared_widgets.dart';
import '../features/backup/backup_screen.dart';
import '../features/booking/booking_screen.dart';
import '../features/branches/branches_screen.dart';
import '../features/catalog/categories_screen.dart';
import '../features/catalog/items_screen.dart';
import '../features/closing/closing_dialog.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/order/order_screen.dart';
import '../features/order/recent_orders_screen.dart';
import '../features/reports/closing_report_screen.dart';
import '../features/reports/order_report_screen.dart';
import '../features/reports/profit_loss_report_screen.dart';
import '../features/reports/report_shell_bridge.dart';
import '../features/reports/reports_screen.dart';
import '../features/reports/summary_report_screen.dart';
import '../features/reports/ticket_return_report_screen.dart';
import '../features/reports/trial_balance_report_screen.dart';
import '../features/rides/ride_management_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/tickets/history_screen.dart';
import '../features/tickets/park_tickets_screen.dart';
import '../features/tickets/verify_screen.dart';
import '../features/users/users_screen.dart';
import '../models/app_enums.dart';
import '../providers/app_controller.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.controller,
    required this.onLoggedOut,
  });

  final AppController controller;

  /// Parent swaps to LoginScreen. Do not notify ListenableBuilder on logout
  /// in the same frame — that caused `_elements.contains` assertions.
  final VoidCallback onLoggedOut;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool _menuVisible = false;
  bool _itemsShowFilters = false;

  AppController get controller => widget.controller;

  Future<void> _handleLogout(BuildContext context) async {
    final bool? outcome = await showLogoutFlow(context, controller);
    // Cancelled — stay logged in.
    if (outcome == null) return;
    if (!mounted) return;

    // Wait until dialog / print routes finish disposing.
    await WidgetsBinding.instance.endOfFrame;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;

    // Clear session without notifying this shell's ListenableBuilder.
    controller.logout(notify: false);
    widget.onLoggedOut();
  }

  void _toggleMenu() {
    setState(() => _menuVisible = !_menuVisible);
  }

  void _closeMenu() {
    if (!_menuVisible) return;
    setState(() => _menuVisible = false);
  }

  void _selectSection(AppSection section) {
    controller.setSection(section);
    if (section != AppSection.items) {
      _itemsShowFilters = false;
    }
    _closeMenu();
  }

  bool get _isReportSection => switch (controller.section) {
        AppSection.reports ||
        AppSection.orderReport ||
        AppSection.summaryReport ||
        AppSection.closingReport ||
        AppSection.trialBalance ||
        AppSection.profitLoss ||
        AppSection.ticketReturn =>
          true,
        _ => false,
      };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) {
        final ReportShellBridge reportBridge =
            context.watch<ReportShellBridge>();
        return ParkBackground(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double width = constraints.maxWidth;
              final bool phone = width < 720;
              final bool compact = width < 1180;
              final double menuWidth = (width * (phone ? 0.84 : 0.34)).clamp(
                280.0,
                360.0,
              );
              final String sectionTitle = controller.section.label;
              final IconData sectionIcon = controller.section.icon;

              return Scaffold(
                backgroundColor: Colors.transparent,
                body: SafeArea(
                  child: Padding(
                    padding: EdgeInsets.all(phone ? 8 : 12),
                    child: Stack(
                      children: <Widget>[
                        Positioned.fill(
                          child: Padding(
                            padding: EdgeInsets.only(top: phone ? 54 : 60),
                            child: _buildContent(compact: compact),
                          ),
                        ),
                        // Tap outside drawer to close — no grey sheet.
                        if (_menuVisible)
                          Positioned(
                            left: menuWidth,
                            top: 0,
                            right: 0,
                            bottom: 0,
                            child: GestureDetector(
                              onTap: _closeMenu,
                              behavior: HitTestBehavior.opaque,
                              child: const SizedBox.expand(),
                            ),
                          ),
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          left: _menuVisible ? 0 : -menuWidth - 24,
                          top: 0,
                          bottom: 0,
                          child: SizedBox(
                            width: menuWidth,
                            child: AppSideMenuPanel(
                              current: controller.section,
                              operatorName: controller.operatorName,
                              branchName: controller.currentBranch.name,
                              isDarkMode: controller.isDarkMode,
                              menuSections: AppSectionX.menuSectionsFor(
                                controller.currentUser?.permissions ??
                                    const <String>[],
                              ),
                              onChanged: _selectSection,
                              onLogout: () {
                                _closeMenu();
                                _handleLogout(context);
                              },
                              onToggleTheme: controller.toggleThemeMode,
                            ),
                          ),
                        ),
                        if (!_menuVisible)
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: Padding(
                              padding: EdgeInsets.only(right: phone ? 8 : 12),
                              child: Row(
                                children: <Widget>[
                                  _MenuToggleButton(
                                    visible: false,
                                    onPressed: _toggleMenu,
                                    phone: phone,
                                  ),
                                  const SizedBox(width: 12),
                                  Icon(
                                    sectionIcon,
                                    color: AppUi.accent,
                                    size: phone ? 22 : 24,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      sectionTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: phone ? 18 : 20,
                                        fontWeight: FontWeight.w800,
                                        color: AppUi.ink(context),
                                      ),
                                    ),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      if (controller.section ==
                                          AppSection.items)
                                        IconButton(
                                          tooltip: _itemsShowFilters
                                              ? 'Hide filters'
                                              : 'Show filters',
                                          onPressed: () => setState(
                                            () => _itemsShowFilters =
                                                !_itemsShowFilters,
                                          ),
                                          icon: Icon(
                                            _itemsShowFilters
                                                ? Icons.filter_alt
                                                : Icons.filter_alt_outlined,
                                            color: _itemsShowFilters
                                                ? AppUi.accent
                                                : AppUi.muted(context),
                                          ),
                                        ),
                                      if (_isReportSection &&
                                          reportBridge.supportsFilters)
                                        IconButton(
                                          tooltip: reportBridge.showFilters
                                              ? 'Hide filters'
                                              : 'Show filters',
                                          onPressed: reportBridge.toggleFilters,
                                          icon: Icon(
                                            reportBridge.showFilters
                                                ? Icons.filter_alt
                                                : Icons.filter_alt_outlined,
                                            color: reportBridge.showFilters
                                                ? AppUi.accent
                                                : AppUi.muted(context),
                                          ),
                                        ),
                                      if (_isReportSection)
                                        PopupMenuButton<String>(
                                          tooltip: 'Generate / Export',
                                          enabled: reportBridge.hasExport &&
                                              !reportBridge.busy,
                                          offset: const Offset(0, 40),
                                          onSelected: reportBridge.runAction,
                                          itemBuilder: (BuildContext context) =>
                                              const <PopupMenuEntry<String>>[
                                            PopupMenuItem<String>(
                                              value: 'generate',
                                              child: ListTile(
                                                dense: true,
                                                contentPadding: EdgeInsets.zero,
                                                leading: Icon(
                                                  Icons.auto_awesome_outlined,
                                                ),
                                                title: Text('Generate Report'),
                                              ),
                                            ),
                                            PopupMenuDivider(),
                                            PopupMenuItem<String>(
                                              value: 'print',
                                              child: ListTile(
                                                dense: true,
                                                contentPadding: EdgeInsets.zero,
                                                leading:
                                                    Icon(Icons.print_outlined),
                                                title: Text('Print'),
                                              ),
                                            ),
                                            PopupMenuItem<String>(
                                              value: 'pdf',
                                              child: ListTile(
                                                dense: true,
                                                contentPadding: EdgeInsets.zero,
                                                leading: Icon(
                                                  Icons.picture_as_pdf_outlined,
                                                ),
                                                title: Text('PDF'),
                                              ),
                                            ),
                                            PopupMenuItem<String>(
                                              value: 'excel',
                                              child: ListTile(
                                                dense: true,
                                                contentPadding: EdgeInsets.zero,
                                                leading: Icon(
                                                  Icons.grid_on_outlined,
                                                ),
                                                title: Text('Excel'),
                                              ),
                                            ),
                                            PopupMenuItem<String>(
                                              value: 'share',
                                              child: ListTile(
                                                dense: true,
                                                contentPadding: EdgeInsets.zero,
                                                leading:
                                                    Icon(Icons.share_outlined),
                                                title: Text('Share'),
                                              ),
                                            ),
                                          ],
                                          child: Padding(
                                            padding: const EdgeInsets.all(8),
                                            child: reportBridge.busy
                                                ? const SizedBox(
                                                    width: 22,
                                                    height: 22,
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                                  )
                                                : Icon(
                                                    Icons.description_outlined,
                                                    color: AppUi.ink(context),
                                                  ),
                                          ),
                                        ),
                                      if (controller.section ==
                                          AppSection.reports)
                                        IconButton(
                                          tooltip: 'Add Report',
                                          onPressed: reportBridge.hasAddReport
                                              ? reportBridge.addReport
                                              : null,
                                          icon: Icon(
                                            Icons.note_add_outlined,
                                            color: AppUi.ink(context),
                                          ),
                                        ),
                                      const LanSyncBadge(),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildContent({required bool compact}) {
    switch (controller.section) {
      case AppSection.dashboard:
        return DashboardScreen(controller: controller);
      case AppSection.order:
        return OrderScreen(controller: controller, ticketsMode: true);
      case AppSection.foodPos:
        return OrderScreen(controller: controller, ticketsMode: false);
      case AppSection.recentOrders:
        return RecentOrdersScreen(controller: controller);
      case AppSection.parkTickets:
        return ParkTicketsScreen(controller: controller, compact: compact);
      case AppSection.rides:
        return RideManagementScreen(controller: controller);
      case AppSection.booking:
        return BookingScreen(controller: controller, compact: compact);
      case AppSection.verify:
        return VerifyScreen(controller: controller);
      case AppSection.history:
        return HistoryScreen(bookings: controller.bookings);
      case AppSection.reports:
        return ReportsScreen(controller: controller);
      case AppSection.orderReport:
        return OrderReportScreen(controller: controller);
      case AppSection.summaryReport:
        return SummaryReportScreen(controller: controller);
      case AppSection.closingReport:
        return ClosingReportScreen(controller: controller);
      case AppSection.trialBalance:
        return TrialBalanceReportScreen(controller: controller);
      case AppSection.profitLoss:
        return ProfitLossReportScreen(controller: controller);
      case AppSection.ticketReturn:
        return TicketReturnReportScreen(controller: controller);
      case AppSection.backup:
        return BackupScreen(controller: controller);
      case AppSection.items:
        return ItemsScreen(
          controller: controller,
          showFilters: _itemsShowFilters,
        );
      case AppSection.categories:
        return CategoriesScreen(controller: controller);
      case AppSection.users:
        return UsersScreen(controller: controller);
      case AppSection.branches:
        return BranchesScreen(controller: controller);
      case AppSection.settings:
        return SettingsScreen(controller: controller);
    }
  }
}

class _MenuToggleButton extends StatelessWidget {
  const _MenuToggleButton({
    required this.visible,
    required this.onPressed,
    required this.phone,
  });

  final bool visible;
  final VoidCallback onPressed;
  final bool phone;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: phone ? 44 : 48,
          height: phone ? 44 : 48,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: AppUi.surface(context),
            border: Border.all(
              color: visible ? AppUi.accent : AppUi.border(context),
            ),
          ),
          child: Icon(
            visible ? Icons.close_rounded : Icons.menu_rounded,
            color: AppUi.ink(context),
          ),
        ),
      ),
    );
  }
}

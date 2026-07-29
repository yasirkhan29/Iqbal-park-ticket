import 'package:flutter/material.dart';

import '../core/widgets/lan_sync_badge.dart';
import '../core/widgets/shared_widgets.dart';
import '../features/booking/booking_screen.dart';
import '../features/branches/branches_screen.dart';
import '../features/catalog/categories_screen.dart';
import '../features/catalog/items_screen.dart';
import '../features/closing/closing_dialog.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/order/order_screen.dart';
import '../features/reports/closing_report_screen.dart';
import '../features/reports/order_report_screen.dart';
import '../features/reports/reports_screen.dart';
import '../features/reports/summary_report_screen.dart';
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
    _closeMenu();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) {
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
                        if (_menuVisible)
                          Positioned.fill(
                            child: GestureDetector(
                              onTap: _closeMenu,
                              child: Container(
                                color: Colors.black.withValues(alpha: 0.18),
                              ),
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
                              onChanged: _selectSection,
                              onLogout: () {
                                _closeMenu();
                                _handleLogout(context);
                              },
                              onToggleTheme: controller.toggleThemeMode,
                              onClose: _closeMenu,
                            ),
                          ),
                        ),
                        Positioned(
                          top: 0,
                          left: 0,
                          child: _MenuToggleButton(
                            visible: _menuVisible,
                            onPressed: _toggleMenu,
                            phone: phone,
                          ),
                        ),
                        const Positioned(
                          top: 0,
                          right: 0,
                          child: LanSyncBadge(),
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
        return OrderScreen(controller: controller);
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
      case AppSection.items:
        return ItemsScreen(controller: controller);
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

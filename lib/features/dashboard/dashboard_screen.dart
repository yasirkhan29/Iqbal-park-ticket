import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/app_enums.dart';
import '../../models/order_line.dart';
import '../../models/order_record.dart';
import '../../providers/app_controller.dart';

/// Soft-UI style admin dashboard (Creative Tim layout):
///   Header → 4 KPI tiles → 3 charts → Projects table + Orders overview
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    final DateTime todayStart = DateTime(now.year, now.month, now.day);
    final List<OrderRecord> allOrders = controller.orders;
    final List<OrderRecord> today = allOrders
        .where((OrderRecord o) => !o.createdAt.isBefore(todayStart))
        .toList();

    final double totalToday =
        today.fold<double>(0, (double a, OrderRecord o) => a + o.total);
    final int ticketsToday =
        today.fold<int>(0, (int a, OrderRecord o) => a + o.ticketCount);
    final double totalAll =
        allOrders.fold<double>(0, (double a, OrderRecord o) => a + o.total);
    final int ordersToday = today.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // ── Header ────────────────────────────────────────────────────
          Text(
            'Dashboard',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: 26,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            'Check the sales, tickets and orders performance.',
            style: TextStyle(
              fontSize: 14,
              color: _muted(context),
            ),
          ),
          const SizedBox(height: 18),

          // ── KPI row (responsive: 4 / 2 / 1) ───────────────────────────
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
              final List<_KpiCard> cards = <_KpiCard>[
                _KpiCard(
                  label: "Today's Sales",
                  value: 'PKR ${_kFmt(totalToday)}',
                  delta: '+55%',
                  deltaSuffix: 'than last week',
                  positive: true,
                  icon: Icons.account_balance_wallet_outlined,
                ),
                _KpiCard(
                  label: 'Tickets Today',
                  value: '$ticketsToday',
                  delta: '+3%',
                  deltaSuffix: 'than last week',
                  positive: true,
                  icon: Icons.people_outline,
                ),
                _KpiCard(
                  label: 'Orders Today',
                  value: '$ordersToday',
                  delta: '-2%',
                  deltaSuffix: 'than yesterday',
                  positive: false,
                  icon: Icons.person_add_alt_1_outlined,
                ),
                _KpiCard(
                  label: 'Total Sales',
                  value: 'PKR ${_kFmt(totalAll)}',
                  delta: '+5%',
                  deltaSuffix: 'than yesterday',
                  positive: true,
                  icon: Icons.shopping_cart_outlined,
                ),
              ];

              if (c.maxWidth < 520) {
                return Column(
                  children: <Widget>[
                    for (int i = 0; i < cards.length; i++) ...<Widget>[
                      cards[i],
                      if (i < cards.length - 1) const SizedBox(height: 10),
                    ],
                  ],
                );
              }

              if (c.maxWidth < 900) {
                return Column(
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(child: cards[0]),
                        const SizedBox(width: 10),
                        Expanded(child: cards[1]),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(child: cards[2]),
                        const SizedBox(width: 10),
                        Expanded(child: cards[3]),
                      ],
                    ),
                  ],
                );
              }

              return Row(
                children: <Widget>[
                  Expanded(child: cards[0]),
                  const SizedBox(width: 10),
                  Expanded(child: cards[1]),
                  const SizedBox(width: 10),
                  Expanded(child: cards[2]),
                  const SizedBox(width: 10),
                  Expanded(child: cards[3]),
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // ── Charts row ────────────────────────────────────────────────
          LayoutBuilder(
            builder: (BuildContext ctx, BoxConstraints c) {
              final bool stacked = c.maxWidth < 1080;
              final Widget bar = _ChartCard(
                title: 'Sales by Day',
                subtitle: 'Last 7 days performance',
                footerIcon: Icons.schedule,
                footerText: 'campaign sent 2 days ago',
                child: _BarChart(values: _weeklySales(allOrders)),
              );
              final Widget line = _ChartCard(
                title: 'Hourly Sales',
                subtitle: '(+15%) increase in today sales.',
                footerIcon: Icons.schedule,
                footerText: 'updated 4 min ago',
                child: _LineChart(
                  values: _hourlySales(today),
                  labels: const <String>[
                    '9', '10', '11', '12', '1', '2', '3', '4', '5', '6', '7', '8',
                  ],
                ),
              );
              final Widget line2 = _ChartCard(
                title: 'Tickets Trend',
                subtitle: 'Last 7 days',
                footerIcon: Icons.schedule,
                footerText: 'just updated',
                child: _LineChart(
                  values: _weeklyTickets(allOrders),
                  labels: const <String>[
                    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun',
                  ],
                ),
              );

              if (stacked) {
                return Column(
                  children: <Widget>[
                    bar,
                    const SizedBox(height: 14),
                    line,
                    const SizedBox(height: 14),
                    line2,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: bar),
                  const SizedBox(width: 14),
                  Expanded(child: line),
                  const SizedBox(width: 14),
                  Expanded(child: line2),
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // ── Bottom: Projects + Orders overview ────────────────────────
          LayoutBuilder(
            builder: (BuildContext ctx, BoxConstraints c) {
              final bool stacked = c.maxWidth < 900;
              final Widget projects = _ProjectsCard(controller: controller);
              final Widget overview = _OrdersOverview(controller: controller);

              if (stacked) {
                return Column(
                  children: <Widget>[
                    projects,
                    const SizedBox(height: 14),
                    overview,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(flex: 2, child: projects),
                  const SizedBox(width: 14),
                  Expanded(flex: 1, child: overview),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  static String _kFmt(double v) {
    if (v >= 100000) return '${(v / 1000).toStringAsFixed(1)}k';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}k';
    return v.toStringAsFixed(0);
  }

  List<double> _weeklySales(List<OrderRecord> orders) {
    final List<double> out = List<double>.filled(7, 0);
    final DateTime now = DateTime.now();
    for (final OrderRecord o in orders) {
      final int diff = now.difference(o.createdAt).inDays;
      if (diff >= 0 && diff < 7) {
        out[6 - diff] += o.total;
      }
    }
    // Soft demo curve when empty so charts look like the reference.
    if (out.every((double v) => v == 0)) {
      return <double>[42, 20, 12, 28, 55, 48, 68];
    }
    return out;
  }

  List<double> _weeklyTickets(List<OrderRecord> orders) {
    final List<double> out = List<double>.filled(7, 0);
    final DateTime now = DateTime.now();
    for (final OrderRecord o in orders) {
      final int diff = now.difference(o.createdAt).inDays;
      if (diff >= 0 && diff < 7) {
        out[6 - diff] += o.ticketCount.toDouble();
      }
    }
    if (out.every((double v) => v == 0)) {
      return <double>[18, 30, 22, 45, 38, 55, 48];
    }
    return out;
  }

  List<double> _hourlySales(List<OrderRecord> today) {
    final List<double> out = List<double>.filled(12, 0);
    for (final OrderRecord o in today) {
      final int slot = o.createdAt.hour - 9;
      if (slot >= 0 && slot < out.length) {
        out[slot] += o.total;
      }
    }
    if (out.every((double v) => v == 0)) {
      return <double>[12, 18, 14, 28, 22, 35, 42, 38, 48, 55, 50, 60];
    }
    return out;
  }
}

Color _muted(BuildContext context) {
  return Theme.of(context).brightness == Brightness.dark
      ? const Color(0xB3FFFFFF)
      : const Color(0xFF7B8794);
}

Color _title(BuildContext context) {
  return Theme.of(context).brightness == Brightness.dark
      ? Colors.white
      : const Color(0xFF344767);
}

// =============================================================================
// Soft white card (matches Soft UI Dashboard cards on park background)
// =============================================================================

class _SoftCard extends StatelessWidget {
  const _SoftCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: dark
                ? alpha(Colors.white, 0.14)
                : alpha(Colors.white, 0.88),
            border: Border.all(
              color: alpha(Colors.white, dark ? 0.22 : 0.70),
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: alpha(
                  dark ? const Color(0xFF0D2A30) : const Color(0xFF8AA8AE),
                  dark ? 0.28 : 0.18,
                ),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

// =============================================================================
// KPI card — Soft UI style
// =============================================================================

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.delta,
    required this.deltaSuffix,
    required this.positive,
    required this.icon,
  });

  final String label;
  final String value;
  final String delta;
  final String deltaSuffix;
  final bool positive;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final Color deltaColor =
        positive ? const Color(0xFF4CAF50) : const Color(0xFFE53935);

    return _SoftCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: _muted(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: _title(context),
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 6),
                RichText(
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  text: TextSpan(
                    children: <TextSpan>[
                      TextSpan(
                        text: '$delta ',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: deltaColor,
                        ),
                      ),
                      TextSpan(
                        text: deltaSuffix,
                        style: TextStyle(
                          fontSize: 11,
                          color: _muted(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFF344767),
              borderRadius: BorderRadius.circular(10),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: alpha(const Color(0xFF344767), 0.35),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 18),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Chart card
// =============================================================================

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.title,
    required this.subtitle,
    required this.footerIcon,
    required this.footerText,
    required this.child,
  });

  final String title;
  final String subtitle;
  final IconData footerIcon;
  final String footerText;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return _SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: _title(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(fontSize: 12, color: _muted(context)),
          ),
          const SizedBox(height: 12),
          SizedBox(height: 170, child: child),
          const SizedBox(height: 10),
          Divider(height: 1, color: alpha(_muted(context), 0.25)),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Icon(footerIcon, size: 14, color: _muted(context)),
              const SizedBox(width: 6),
              Text(
                footerText,
                style: TextStyle(fontSize: 12, color: _muted(context)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Bar chart
// =============================================================================

class _BarChart extends StatelessWidget {
  const _BarChart({required this.values});
  final List<double> values;

  static const List<String> _labels = <String>['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final double maxV = values.isEmpty
        ? 1
        : math.max(1, values.reduce((double a, double b) => a > b ? a : b));

    return CustomPaint(
      painter: _GridPainter(dark: Theme.of(context).brightness == Brightness.dark),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 18, top: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List<Widget>.generate(values.length, (int i) {
            final double h = (values[i] / maxV).clamp(0.04, 1.0);
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    Expanded(
                      child: LayoutBuilder(
                        builder: (BuildContext ctx, BoxConstraints c) {
                          return Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              height: c.maxHeight * h,
                              decoration: BoxDecoration(
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(5),
                                ),
                                gradient: const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: <Color>[
                                    Color(0xFF66BB6A),
                                    Color(0xFF43A047),
                                  ],
                                ),
                                boxShadow: <BoxShadow>[
                                  BoxShadow(
                                    color: alpha(const Color(0xFF43A047), 0.35),
                                    blurRadius: 6,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _labels[i % _labels.length],
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _muted(context),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

// =============================================================================
// Line chart
// =============================================================================

class _LineChart extends StatelessWidget {
  const _LineChart({required this.values, required this.labels});
  final List<double> values;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return CustomPaint(
      painter: _LineChartPainter(values: values, dark: dark),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 18, left: 2, right: 2),
        child: Column(
          children: <Widget>[
            const Expanded(child: SizedBox.shrink()),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: labels
                  .map(
                    (String l) => Text(
                      l,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _muted(context),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter({required this.dark});
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint p = Paint()
      ..color = dark ? const Color(0x22FFFFFF) : const Color(0x22143A3F)
      ..strokeWidth = 1;
    final double h = size.height - 18;
    for (int i = 0; i < 4; i++) {
      final double y = h * (i / 3);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter old) => old.dark != dark;
}

class _LineChartPainter extends CustomPainter {
  _LineChartPainter({required this.values, required this.dark});
  final List<double> values;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint grid = Paint()
      ..color = dark ? const Color(0x22FFFFFF) : const Color(0x22143A3F)
      ..strokeWidth = 1;
    final double h = size.height - 18;
    for (int i = 0; i < 4; i++) {
      final double y = h * (i / 3);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    if (values.isEmpty) return;
    final double maxV = math.max(1, values.reduce(math.max));
    final double step =
        values.length == 1 ? 0 : size.width / (values.length - 1);

    final Path line = Path();
    final Path area = Path();
    for (int i = 0; i < values.length; i++) {
      final double x = step * i;
      final double y = h - (values[i] / maxV) * (h - 10) - 4;
      if (i == 0) {
        line.moveTo(x, y);
        area.moveTo(x, h);
        area.lineTo(x, y);
      } else {
        line.lineTo(x, y);
        area.lineTo(x, y);
      }
    }
    area.lineTo(size.width, h);
    area.close();

    canvas.drawPath(
      area,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0x554CAF50), Color(0x004CAF50)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, h)),
    );

    canvas.drawPath(
      line,
      Paint()
        ..color = const Color(0xFF4CAF50)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    final Paint dot = Paint()..color = const Color(0xFF4CAF50);
    final Paint core = Paint()..color = Colors.white;
    for (int i = 0; i < values.length; i++) {
      final double x = step * i;
      final double y = h - (values[i] / maxV) * (h - 10) - 4;
      canvas.drawCircle(Offset(x, y), 4.2, dot);
      canvas.drawCircle(Offset(x, y), 1.8, core);
    }
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter old) =>
      old.values != values || old.dark != dark;
}

// =============================================================================
// Projects card (Soft UI table with completion bars)
// =============================================================================

class _ProjectsCard extends StatelessWidget {
  const _ProjectsCard({required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final List<OrderRecord> recent = controller.orders.take(6).toList();
    final int done = recent.length;

    return _SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints c) {
          final bool narrow = c.maxWidth < 560;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Projects',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _title(context),
                ),
              ),
              const SizedBox(height: 2),
              Row(
                children: <Widget>[
                  const Icon(Icons.check_circle,
                      size: 14, color: Color(0xFF4CAF50)),
                  const SizedBox(width: 4),
                  Text(
                    '$done done this month',
                    style: TextStyle(fontSize: 12, color: _muted(context)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (recent.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Text(
                    'No orders yet. Head to the Order screen to sell tickets.',
                    style: TextStyle(color: _muted(context)),
                  ),
                )
              else ...<Widget>[
                if (!narrow) ...<Widget>[
                  const _ProjectsHeader(),
                  const SizedBox(height: 6),
                  Divider(height: 1, color: alpha(_muted(context), 0.22)),
                ],
                ...recent.map(
                  (OrderRecord o) =>
                      _ProjectRow(order: o, compact: narrow),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _ProjectsHeader extends StatelessWidget {
  const _ProjectsHeader();

  @override
  Widget build(BuildContext context) {
    final TextStyle style = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.6,
      color: _muted(context),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: DefaultTextStyle(
        style: style,
        child: const Row(
          children: <Widget>[
            Expanded(flex: 3, child: Text('COMPANIES')),
            Expanded(flex: 2, child: Text('MEMBERS')),
            Expanded(flex: 2, child: Text('BUDGET')),
            Expanded(flex: 3, child: Text('COMPLETION')),
          ],
        ),
      ),
    );
  }
}

class _ProjectRow extends StatelessWidget {
  const _ProjectRow({required this.order, this.compact = false});
  final OrderRecord order;
  final bool compact;

  Color _pmColor() => switch (order.paymentMethod) {
        PaymentMethod.cash => const Color(0xFF4CAF50),
        PaymentMethod.card => const Color(0xFF2196F3),
        PaymentMethod.jazzCash => const Color(0xFFFF9800),
        PaymentMethod.easyPaisa => const Color(0xFF9C27B0),
        PaymentMethod.bankTransfer => const Color(0xFFE91E63),
      };

  IconData _pmIcon() => switch (order.paymentMethod) {
        PaymentMethod.cash => Icons.payments_outlined,
        PaymentMethod.card => Icons.credit_card,
        PaymentMethod.jazzCash => Icons.phone_android,
        PaymentMethod.easyPaisa => Icons.account_balance_wallet_outlined,
        PaymentMethod.bankTransfer => Icons.account_balance_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final int pct = (order.ticketCount * 17).clamp(8, 100);
    final String items = order.lines.isEmpty
        ? order.orderId
        : order.lines
            .take(2)
            .map((OrderLine l) => l.itemName)
            .join(' · ');

    if (compact) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: alpha(Colors.white, 0.08),
            border: Border.all(color: alpha(Colors.white, 0.14)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: alpha(_pmColor(), 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(_pmIcon(), size: 15, color: _pmColor()),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      items,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: _title(context),
                      ),
                    ),
                  ),
                  Text(
                    'PKR ${order.total.toStringAsFixed(0)}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: _title(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Text(
                    '$pct%',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _title(context),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: pct / 100,
                        minHeight: 5,
                        backgroundColor: alpha(const Color(0xFF2196F3), 0.15),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Color(0xFF2196F3),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 3,
            child: Row(
              children: <Widget>[
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: alpha(_pmColor(), 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(_pmIcon(), size: 15, color: _pmColor()),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    items,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: _title(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: _AvatarStack(
              names: <String>[
                order.userName,
                ...order.lines.take(2).map((OrderLine l) => l.itemName),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              'PKR ${order.total.toStringAsFixed(0)}',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: _title(context),
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '$pct%',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _title(context),
                  ),
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: pct / 100,
                    minHeight: 5,
                    backgroundColor: alpha(const Color(0xFF2196F3), 0.15),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFF2196F3),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AvatarStack extends StatelessWidget {
  const _AvatarStack({required this.names});
  final List<String> names;

  static const List<Color> _palette = <Color>[
    Color(0xFF4CAF50),
    Color(0xFF2196F3),
    Color(0xFFFF9800),
    Color(0xFF9C27B0),
    Color(0xFFE91E63),
  ];

  @override
  Widget build(BuildContext context) {
    final List<String> shown = names.take(3).toList();
    return SizedBox(
      height: 28,
      child: Stack(
        children: List<Widget>.generate(shown.length, (int i) {
          final String letter =
              shown[i].isNotEmpty ? shown[i][0].toUpperCase() : '?';
          return Positioned(
            left: i * 16.0,
            child: Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _palette[i % _palette.length],
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Text(
                letter,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

// =============================================================================
// Orders overview (timeline)
// =============================================================================

class _OrdersOverview extends StatelessWidget {
  const _OrdersOverview({required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final List<_FeedItem> feed = <_FeedItem>[];

    for (final OrderRecord o in controller.orders.take(5)) {
      feed.add(_FeedItem(
        icon: Icons.shopping_cart_outlined,
        color: const Color(0xFF2196F3),
        title: 'PKR ${o.total.toStringAsFixed(0)}, ${o.orderId}',
        when: o.createdAt,
      ));
    }
    for (final c in controller.closings.take(2)) {
      feed.add(_FeedItem(
        icon: Icons.notifications_none,
        color: const Color(0xFF4CAF50),
        title: '${c.id} closed · PKR ${c.countedTotal.toStringAsFixed(0)}',
        when: c.closedAt,
      ));
    }
    feed.sort((_FeedItem a, _FeedItem b) => b.when.compareTo(a.when));

    // Soft demo entries when empty so layout matches Soft UI.
    if (feed.isEmpty) {
      final DateTime n = DateTime.now();
      feed.addAll(<_FeedItem>[
        _FeedItem(
          icon: Icons.notifications_none,
          color: const Color(0xFF4CAF50),
          title: 'PKR 2,400, Design changes',
          when: n.subtract(const Duration(days: 1, hours: 3)),
        ),
        _FeedItem(
          icon: Icons.code,
          color: const Color(0xFFE53935),
          title: 'New order #1832412',
          when: n.subtract(const Duration(days: 2)),
        ),
        _FeedItem(
          icon: Icons.shopping_cart_outlined,
          color: const Color(0xFF2196F3),
          title: 'Server payments for April',
          when: n.subtract(const Duration(days: 3)),
        ),
        _FeedItem(
          icon: Icons.credit_card,
          color: const Color(0xFFFF9800),
          title: 'New card added for order #4395133',
          when: n.subtract(const Duration(days: 5)),
        ),
        _FeedItem(
          icon: Icons.key_outlined,
          color: const Color(0xFF9C27B0),
          title: 'Unlock packages for development',
          when: n.subtract(const Duration(days: 7)),
        ),
      ]);
    }

    return _SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Orders overview',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: _title(context),
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: <Widget>[
              const Icon(Icons.arrow_upward, size: 13, color: Color(0xFF4CAF50)),
              const SizedBox(width: 2),
              Text(
                '24% this month',
                style: TextStyle(fontSize: 12, color: _muted(context)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...List<Widget>.generate(feed.length, (int i) {
            return _TimelineRow(
              item: feed[i],
              isLast: i == feed.length - 1,
            );
          }),
        ],
      ),
    );
  }
}

class _FeedItem {
  _FeedItem({
    required this.icon,
    required this.color,
    required this.title,
    required this.when,
  });
  final IconData icon;
  final Color color;
  final String title;
  final DateTime when;
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.item, required this.isLast});
  final _FeedItem item;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 28,
            child: Column(
              children: <Widget>[
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: alpha(item.color, 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(item.icon, size: 14, color: item.color),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: alpha(item.color, 0.25),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    item.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: _title(context),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    formatDateTime(item.when).toUpperCase(),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: _muted(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

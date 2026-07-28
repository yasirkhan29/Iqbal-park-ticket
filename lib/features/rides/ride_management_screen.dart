import 'package:flutter/material.dart';

import '../../core/widgets/glass_button.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/app_enums.dart';
import '../../models/ride_info.dart';
import '../../providers/app_controller.dart';
import '../reports/report_layout.dart';

class RideManagementScreen extends StatefulWidget {
  const RideManagementScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<RideManagementScreen> createState() => _RideManagementScreenState();
}

class _RideManagementScreenState extends State<RideManagementScreen> {
  String _query = '';
  RideStatus? _statusFilter;

  Color _statusColor(RideStatus status) {
    return switch (status) {
      RideStatus.open => const Color(0xFF2ED47A),
      RideStatus.closed => const Color(0xFFFF6B6B),
      RideStatus.maintenance => const Color(0xFFFFB155),
    };
  }

  @override
  Widget build(BuildContext context) {
    final List<RideInfo> rides = widget.controller.rides;
    final int openCount =
        rides.where((RideInfo r) => r.status == RideStatus.open).length;
    final int maintenanceCount =
        rides.where((RideInfo r) => r.status == RideStatus.maintenance).length;
    final int closedCount =
        rides.where((RideInfo r) => r.status == RideStatus.closed).length;

    final List<RideInfo> filtered = rides.where((RideInfo r) {
      if (_statusFilter != null && r.status != _statusFilter) return false;
      if (_query.isEmpty) return true;
      final String q = _query.toLowerCase();
      return r.name.toLowerCase().contains(q) ||
          r.category.toLowerCase().contains(q);
    }).toList();

    return ReportPageBody(
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Expanded(
              child: ReportPageHeader(
                title: 'Ride Management',
                subtitle:
                    'Manage ride availability, pricing and operating status.',
                icon: Icons.attractions_outlined,
              ),
            ),
            const SizedBox(width: 12),
            GlassButton(
              label: 'Add Ride',
              icon: Icons.add,
              onPressed: () =>
                  _showAddRideDialog(context, widget.controller),
            ),
          ],
        ),
        ReportStatsRow(
          items: <ReportStatItem>[
            ReportStatItem(
              label: 'Total Rides',
              value: '${rides.length}',
              icon: Icons.attractions_outlined,
              accent: const Color(0xFF5CD6FF),
            ),
            ReportStatItem(
              label: 'Open Now',
              value: '$openCount',
              icon: Icons.check_circle_outline,
              accent: const Color(0xFF2ED47A),
            ),
            ReportStatItem(
              label: 'Maintenance',
              value: '$maintenanceCount',
              icon: Icons.build_circle_outlined,
              accent: const Color(0xFFFFB155),
            ),
            ReportStatItem(
              label: 'Closed',
              value: '$closedCount',
              icon: Icons.cancel_outlined,
              accent: const Color(0xFFFF6B6B),
            ),
          ],
        ),
        ReportCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const ReportSectionTitle(
                title: 'Filters',
                subtitle: 'Search by name or category, or filter by status.',
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints c) {
                  final bool stacked = c.maxWidth < 640;
                  final Widget search = TextField(
                    onChanged: (String v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Search rides',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: alpha(Colors.white, 0.08),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  );
                  final Widget status = Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: alpha(Colors.white, 0.08),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<RideStatus?>(
                        value: _statusFilter,
                        isExpanded: true,
                        hint: const Text('All Statuses'),
                        items: <DropdownMenuItem<RideStatus?>>[
                          const DropdownMenuItem<RideStatus?>(
                            value: null,
                            child: Text('All Statuses'),
                          ),
                          ...RideStatus.values.map(
                            (RideStatus s) => DropdownMenuItem<RideStatus?>(
                              value: s,
                              child: Text(s.label),
                            ),
                          ),
                        ],
                        onChanged: (RideStatus? v) =>
                            setState(() => _statusFilter = v),
                      ),
                    ),
                  );
                  if (stacked) {
                    return Column(
                      children: <Widget>[
                        search,
                        const SizedBox(height: 10),
                        status,
                      ],
                    );
                  }
                  return Row(
                    children: <Widget>[
                      Expanded(flex: 2, child: search),
                      const SizedBox(width: 12),
                      Expanded(child: status),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        ReportCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ReportSectionTitle(
                title: 'Rides',
                subtitle: filtered.isEmpty
                    ? 'No rides match filters'
                    : '${filtered.length} rides',
              ),
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                const ReportEmptyState(
                  message: 'No rides found.',
                  icon: Icons.attractions_outlined,
                )
              else
                LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints c) {
                    final bool compact = c.maxWidth < 900;
                    if (compact) {
                      return Column(
                        children: filtered
                            .map(
                              (RideInfo ride) => _RideListTile(
                                ride: ride,
                                statusColor: _statusColor(ride.status),
                                onStatusChanged: (RideStatus s) => widget
                                    .controller
                                    .updateRideStatus(ride.id, s),
                              ),
                            )
                            .toList(),
                      );
                    }
                    return Column(
                      children: <Widget>[
                        const Row(
                          children: <Widget>[
                            ReportTh('Ride', flex: 3),
                            ReportTh('Category', flex: 2),
                            ReportTh('Duration', flex: 1),
                            ReportTh('Capacity', flex: 1),
                            ReportTh('Price', end: true, flex: 2),
                            ReportTh('Status', end: true, flex: 2),
                            ReportTh('Update', end: true, flex: 2),
                          ],
                        ),
                        Divider(height: 16, color: alpha(Colors.white, 0.16)),
                        ...filtered.map((RideInfo ride) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  flex: 3,
                                  child: Row(
                                    children: <Widget>[
                                      Container(
                                        width: 10,
                                        height: 10,
                                        decoration: BoxDecoration(
                                          color: ride.accent,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          ride.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(flex: 2, child: Text(ride.category)),
                                Expanded(
                                  flex: 1,
                                  child: Text('${ride.durationMinutes}m'),
                                ),
                                Expanded(
                                  flex: 1,
                                  child: Text('${ride.capacity}'),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    'PKR ${ride.price.toStringAsFixed(0)}',
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: StatusPill(
                                      label: ride.status.label,
                                      color: _statusColor(ride.status),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: _StatusDropdown(
                                      value: ride.status,
                                      onChanged: (RideStatus s) => widget
                                          .controller
                                          .updateRideStatus(ride.id, s),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatusDropdown extends StatelessWidget {
  const _StatusDropdown({
    required this.value,
    required this.onChanged,
  });

  final RideStatus value;
  final ValueChanged<RideStatus> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: alpha(Colors.white, 0.08),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<RideStatus>(
          value: value,
          isDense: true,
          items: RideStatus.values
              .map(
                (RideStatus s) => DropdownMenuItem<RideStatus>(
                  value: s,
                  child: Text(s.label, style: const TextStyle(fontSize: 12)),
                ),
              )
              .toList(),
          onChanged: (RideStatus? s) {
            if (s != null) onChanged(s);
          },
        ),
      ),
    );
  }
}

class _RideListTile extends StatelessWidget {
  const _RideListTile({
    required this.ride,
    required this.statusColor,
    required this.onStatusChanged,
  });

  final RideInfo ride;
  final Color statusColor;
  final ValueChanged<RideStatus> onStatusChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: alpha(Colors.white, 0.06),
        border: Border.all(color: alpha(Colors.white, 0.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: ride.accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  ride.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              StatusPill(label: ride.status.label, color: statusColor),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${ride.category} · ${ride.durationMinutes} min · Cap ${ride.capacity}',
            style: TextStyle(color: alpha(Colors.white, 0.72), fontSize: 12),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Text(
                'PKR ${ride.price.toStringAsFixed(0)}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              SizedBox(
                width: 140,
                child: _StatusDropdown(
                  value: ride.status,
                  onChanged: onStatusChanged,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _showAddRideDialog(
  BuildContext context,
  AppController controller,
) async {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController categoryController = TextEditingController();
  final TextEditingController priceController = TextEditingController();
  final TextEditingController capacityController = TextEditingController();
  final TextEditingController durationController = TextEditingController();
  RideStatus selectedStatus = RideStatus.open;

  final String? createdName = await showGlassDialog<String>(
    context: context,
    builder: (BuildContext dialogCtx) {
      return StatefulBuilder(
        builder:
            (BuildContext context, void Function(void Function()) setState) {
          return GlassPane(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Add New Ride',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Create a new ride with pricing and operational details.',
                      style: TextStyle(color: alpha(Colors.white, 0.72)),
                    ),
                    const SizedBox(height: 18),
                    GlassTextField(
                      controller: nameController,
                      label: 'Ride Name',
                      icon: Icons.park_outlined,
                    ),
                    const SizedBox(height: 12),
                    GlassTextField(
                      controller: categoryController,
                      label: 'Category',
                      icon: Icons.category_outlined,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: GlassTextField(
                            controller: priceController,
                            label: 'Ticket Price',
                            icon: Icons.sell_outlined,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: GlassTextField(
                            controller: capacityController,
                            label: 'Capacity',
                            icon: Icons.groups_2_outlined,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: GlassTextField(
                            controller: durationController,
                            label: 'Duration (min)',
                            icon: Icons.timer_outlined,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<RideStatus>(
                            value: selectedStatus,
                            decoration: InputDecoration(
                              labelText: 'Status',
                              filled: true,
                              fillColor: alpha(Colors.white, 0.06),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(18),
                                borderSide: BorderSide(
                                  color: alpha(Colors.white, 0.12),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(18),
                                borderSide: const BorderSide(
                                  color: Color(0xFF2ED47A),
                                ),
                              ),
                            ),
                            dropdownColor: const Color(0xFF29505A),
                            items: RideStatus.values
                                .map(
                                  (RideStatus status) =>
                                      DropdownMenuItem<RideStatus>(
                                    value: status,
                                    child: Text(status.label),
                                  ),
                                )
                                .toList(),
                            onChanged: (RideStatus? value) {
                              if (value != null) {
                                setState(() => selectedStatus = value);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: GlassButton(
                            label: 'Cancel',
                            expand: true,
                            tone: GlassButtonTone.secondary,
                            onPressed: () => Navigator.of(dialogCtx).pop(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: GlassButton(
                            label: 'Save Ride',
                            expand: true,
                            onPressed: () {
                              final String name = nameController.text.trim();
                              final String category =
                                  categoryController.text.trim();
                              final double? price =
                                  double.tryParse(priceController.text.trim());
                              final int? capacity =
                                  int.tryParse(capacityController.text.trim());
                              final int? duration =
                                  int.tryParse(durationController.text.trim());
                              if (name.isEmpty ||
                                  category.isEmpty ||
                                  price == null ||
                                  capacity == null ||
                                  duration == null) {
                                showGlassSnackBar(
                                  context,
                                  'Please complete all ride details.',
                                  error: true,
                                );
                                return;
                              }

                              controller.addRide(
                                name: name,
                                category: category,
                                price: price,
                                capacity: capacity,
                                durationMinutes: duration,
                                status: selectedStatus,
                              );
                              Navigator.of(dialogCtx).pop(name);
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

  if (createdName != null && context.mounted) {
    showGlassSnackBar(context, 'Ride "$createdName" added.');
  }
}

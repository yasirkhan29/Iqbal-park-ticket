import 'package:flutter/material.dart';

import '../../core/widgets/shared_widgets.dart';
import '../../models/branch.dart';
import '../../providers/app_controller.dart';
import '../reports/report_layout.dart';

/// Read-only Branches screen (data comes from server).
class BranchesScreen extends StatelessWidget {
  const BranchesScreen({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return ReportPageBody(
      children: <Widget>[
        const ReportPageHeader(
          title: 'Branches',
          subtitle:
              'Read-only branch directory. Tap a branch to switch the active branch.',
          icon: Icons.store_outlined,
        ),
        ReportStatsRow(
          items: <ReportStatItem>[
            ReportStatItem(
              label: 'Branches',
              value: '${controller.branches.length}',
              icon: Icons.store_outlined,
              accent: const Color(0xFF5CD6FF),
            ),
            ReportStatItem(
              label: 'Active Branch',
              value: controller.currentBranch.name,
              icon: Icons.check_circle_outline,
              accent: const Color(0xFF2ED47A),
            ),
          ],
        ),
        ReportCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ReportSectionTitle(
                title: 'Branch Directory',
                subtitle: 'Select a branch to make it active for this session',
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints c) {
                  final int cols = c.maxWidth > 1100
                      ? 3
                      : c.maxWidth > 700
                          ? 2
                          : 1;
                  final double gap = 12;
                  final double w = cols == 1
                      ? c.maxWidth
                      : (c.maxWidth - gap * (cols - 1)) / cols;

                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: controller.branches.map((Branch b) {
                      final bool active = b.id == controller.currentBranchId;
                      return SizedBox(
                        width: w,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => controller.setBranch(b.id),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              color: active
                                  ? alpha(const Color(0xFF2ED47A), 0.12)
                                  : alpha(Colors.white, 0.06),
                              border: Border.all(
                                color: active
                                    ? alpha(const Color(0xFF2ED47A), 0.45)
                                    : alpha(Colors.white, 0.14),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: alpha(
                                          const Color(0xFF2ED47A),
                                          0.16,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Icon(
                                        Icons.store_outlined,
                                        color: Color(0xFF2ED47A),
                                        size: 18,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        b.name,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    if (active)
                                      const StatusPill(
                                        label: 'Active',
                                        color: Color(0xFF2ED47A),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                _infoRow(Icons.location_city, b.city),
                                const SizedBox(height: 6),
                                _infoRow(Icons.map_outlined, b.address),
                                if (b.phone.isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 6),
                                  _infoRow(Icons.phone_outlined, b.phone),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 16, color: const Color(0xB3FFFFFF)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 13, color: Color(0xD9FFFFFF)),
          ),
        ),
      ],
    );
  }
}

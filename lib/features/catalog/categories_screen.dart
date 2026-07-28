import 'package:flutter/material.dart';

import '../../core/widgets/shared_widgets.dart';
import '../../models/category.dart';
import '../../models/item.dart';
import '../../providers/app_controller.dart';
import '../reports/report_layout.dart';

/// Read-only Categories screen.
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return ReportPageBody(
      children: <Widget>[
        const ReportPageHeader(
          title: 'Categories',
          subtitle: 'Read-only list of item categories from the server.',
          icon: Icons.category_outlined,
        ),
        ReportStatsRow(
          items: <ReportStatItem>[
            ReportStatItem(
              label: 'Categories',
              value: '${controller.categories.length}',
              icon: Icons.category_outlined,
              accent: const Color(0xFF5CD6FF),
            ),
            ReportStatItem(
              label: 'Total Items',
              value: '${controller.items.length}',
              icon: Icons.inventory_2_outlined,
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
                title: 'Category Directory',
                subtitle: '${controller.categories.length} categories',
              ),
              const SizedBox(height: 14),
              if (controller.categories.isEmpty)
                const ReportEmptyState(message: 'No categories available.')
              else
                LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints c) {
                    final int cols = c.maxWidth > 1100
                        ? 4
                        : c.maxWidth > 760
                            ? 3
                            : c.maxWidth > 480
                                ? 2
                                : 1;
                    final double gap = 12;
                    final double w = cols == 1
                        ? c.maxWidth
                        : (c.maxWidth - gap * (cols - 1)) / cols;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: controller.categories.map((ItemCategory cat) {
                        final int itemCount = controller.items
                            .where((Item i) => i.categoryId == cat.id)
                            .length;
                        return SizedBox(
                          width: w,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              color: alpha(Colors.white, 0.06),
                              border: Border.all(
                                color: alpha(Colors.white, 0.14),
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                Container(
                                  width: 8,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: cat.accent,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        cat.name,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '$itemCount items',
                                        style: const TextStyle(
                                          color: Color(0xB3FFFFFF),
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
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
}

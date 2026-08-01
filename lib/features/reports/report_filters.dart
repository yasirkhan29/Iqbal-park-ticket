import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../core/widgets/glass_button.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/branch.dart';
import '../../models/category.dart';
import '../../models/item.dart';
import '../../models/staff_user.dart';
import 'report_layout.dart';

/// Bundle of filter values shared by the Order Report and Summary Report.
class ReportFilterState {
  ReportFilterState({
    required this.from,
    required this.to,
    this.branchId,
    this.userId,
    this.categoryId,
    this.itemId,
    this.paymentLabel,
  });

  DateTime from;
  DateTime to;
  String? branchId;
  String? userId;
  String? categoryId;
  String? itemId;
  String? paymentLabel;

  ReportFilterState copy() => ReportFilterState(
        from: from,
        to: to,
        branchId: branchId,
        userId: userId,
        categoryId: categoryId,
        itemId: itemId,
        paymentLabel: paymentLabel,
      );
}

/// Professional labeled filter grid used by report screens.
class ReportFilterBar extends StatelessWidget {
  const ReportFilterBar({
    super.key,
    required this.filters,
    required this.onChanged,
    required this.branches,
    required this.users,
    required this.categories,
    required this.items,
    required this.paymentLabels,
  });

  final ReportFilterState filters;
  final ValueChanged<ReportFilterState> onChanged;
  final List<Branch> branches;
  final List<StaffUser> users;
  final List<ItemCategory> categories;
  final List<Item> items;
  final List<String> paymentLabels;

  Future<void> _pickDate(BuildContext ctx, bool isFrom) async {
    final DateTime initial = isFrom ? filters.from : filters.to;
    final DateTime? picked = await showDatePicker(
      context: ctx,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) {
      final ReportFilterState next = filters.copy();
      if (isFrom) {
        next.from = picked;
      } else {
        next.to = picked;
      }
      onChanged(next);
    }
  }

  void _update(void Function(ReportFilterState s) fn) {
    final ReportFilterState next = filters.copy();
    fn(next);
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return ReportCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const ReportSectionTitle(
            title: 'Filters',
            subtitle: 'Narrow results by date, branch, user, category and payment.',
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
              final int cols = c.maxWidth > 1100
                  ? 4
                  : c.maxWidth > 720
                      ? 3
                      : c.maxWidth > 480
                          ? 2
                          : 1;
              final double gap = 12;
              final double w =
                  cols == 1 ? c.maxWidth : (c.maxWidth - gap * (cols - 1)) / cols;

              final List<Widget> fields = <Widget>[
                _dateField(
                  context,
                  label: 'From',
                  value: formatShortDate(filters.from),
                  onTap: () => _pickDate(context, true),
                ),
                _dateField(
                  context,
                  label: 'To',
                  value: formatShortDate(filters.to),
                  onTap: () => _pickDate(context, false),
                ),
                _dropdownField<String?>(
                  label: 'Branch',
                  value: filters.branchId,
                  entries: <MapEntry<String?, String>>[
                    const MapEntry<String?, String>(null, 'All Branches'),
                    ...branches.map(
                      (Branch b) => MapEntry<String?, String>(b.id, b.name),
                    ),
                  ],
                  onChanged: (String? v) =>
                      _update((ReportFilterState s) => s.branchId = v),
                ),
                _dropdownField<String?>(
                  label: 'User',
                  value: filters.userId,
                  entries: <MapEntry<String?, String>>[
                    const MapEntry<String?, String>(null, 'All Users'),
                    ...users.map(
                      (StaffUser u) =>
                          MapEntry<String?, String>(u.id, u.displayName),
                    ),
                  ],
                  onChanged: (String? v) =>
                      _update((ReportFilterState s) => s.userId = v),
                ),
                _dropdownField<String?>(
                  label: 'Category',
                  value: filters.categoryId,
                  entries: <MapEntry<String?, String>>[
                    const MapEntry<String?, String>(null, 'All Categories'),
                    ...categories.map(
                      (ItemCategory c) =>
                          MapEntry<String?, String>(c.id, c.name),
                    ),
                  ],
                  onChanged: (String? v) =>
                      _update((ReportFilterState s) => s.categoryId = v),
                ),
                _dropdownField<String?>(
                  label: 'Item',
                  value: filters.itemId,
                  entries: <MapEntry<String?, String>>[
                    const MapEntry<String?, String>(null, 'All Items'),
                    ...items
                        .where(
                          (Item i) =>
                              filters.categoryId == null ||
                              i.categoryId == filters.categoryId,
                        )
                        .map(
                          (Item i) => MapEntry<String?, String>(i.id, i.name),
                        ),
                  ],
                  onChanged: (String? v) =>
                      _update((ReportFilterState s) => s.itemId = v),
                ),
                _dropdownField<String?>(
                  label: 'Payment',
                  value: filters.paymentLabel,
                  entries: <MapEntry<String?, String>>[
                    const MapEntry<String?, String>(null, 'All Payments'),
                    ...paymentLabels.map(
                      (String p) => MapEntry<String?, String>(p, p),
                    ),
                  ],
                  onChanged: (String? v) =>
                      _update((ReportFilterState s) => s.paymentLabel = v),
                ),
                Align(
                  alignment: Alignment.bottomLeft,
                  child: GlassButton(
                    label: 'Reset Filters',
                    icon: Icons.refresh,
                    compact: true,
                    tone: GlassButtonTone.secondary,
                    onPressed: () {
                      _update((ReportFilterState s) {
                        s.from = DateTime.now().subtract(const Duration(days: 7));
                        s.to = DateTime.now();
                        s.branchId = null;
                        s.userId = null;
                        s.categoryId = null;
                        s.itemId = null;
                        s.paymentLabel = null;
                      });
                    },
                  ),
                ),
              ];

              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: fields
                    .map((Widget child) => SizedBox(width: w, child: child))
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _dateField(
    BuildContext context, {
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _label(label),
        const SizedBox(height: 6),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: _fieldBox(context),
            child: Row(
              children: <Widget>[
                const Icon(Icons.event, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    value,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _dropdownField<T>({
    required String label,
    required T value,
    required List<MapEntry<T, String>> entries,
    required ValueChanged<T?> onChanged,
  }) {
    return Builder(
      builder: (BuildContext context) {
        // Avoid DropdownButton assert when selected value is missing
        // (e.g. API user id not present in the seed/local users list).
        final bool hasValue = entries.any(
          (MapEntry<T, String> e) => e.key == value,
        );
        final T safeValue = hasValue ? value : null as T;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _label(label),
            const SizedBox(height: 6),
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: _fieldBox(context),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<T>(
                  value: safeValue,
                  isExpanded: true,
                  items: entries
                      .map(
                        (MapEntry<T, String> e) => DropdownMenuItem<T>(
                          value: e.key,
                          child: Text(
                            e.value,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: onChanged,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _label(String text) {
    return Builder(
      builder: (BuildContext context) {
        final bool dark = Theme.of(context).brightness == Brightness.dark;
        return Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: dark ? const Color(0xB3FFFFFF) : const Color(0xFF5A7478),
          ),
        );
      },
    );
  }

  BoxDecoration _fieldBox(BuildContext context) {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      color: AppUi.fill(context),
      border: Border.all(color: AppUi.border(context)),
    );
  }
}

import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../core/widgets/glass_button.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/branch.dart';
import '../../models/category.dart';
import '../../models/item.dart';
import '../../models/order_record.dart';
import '../../models/staff_user.dart';
import 'report_layout.dart';

/// Quick date presets for reports (screen + print / PDF / share).
enum ReportDateRangePreset { today, full, custom }

/// Bundle of filter values shared by the Order Report and Summary Report.
class ReportFilterState {
  ReportFilterState({
    required this.from,
    required this.to,
    this.preset = ReportDateRangePreset.custom,
    this.branchId,
    this.userId,
    this.userName,
    this.categoryId,
    this.itemId,
    this.paymentLabel,
    this.source,
  });

  DateTime from;
  DateTime to;
  ReportDateRangePreset preset;
  String? branchId;
  String? userId;

  /// Display name of [userId] — shown on printed / exported reports.
  String? userName;
  String? categoryId;
  String? itemId;
  String? paymentLabel;

  /// `null` = Ticket Booking + Food POS together.
  OrderSource? source;

  static DateTime get fullFrom => DateTime(2020, 1, 1);

  static DateTime todayStart([DateTime? now]) {
    final DateTime n = now ?? DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  /// Last 7 days (custom) — previous default for filtered reports.
  factory ReportFilterState.last7Days() {
    final DateTime now = DateTime.now();
    return ReportFilterState(
      from: now.subtract(const Duration(days: 7)),
      to: now,
      preset: ReportDateRangePreset.custom,
    );
  }

  factory ReportFilterState.today() {
    final DateTime start = todayStart();
    return ReportFilterState(
      from: start,
      to: start,
      preset: ReportDateRangePreset.today,
    );
  }

  factory ReportFilterState.full() {
    final DateTime now = DateTime.now();
    return ReportFilterState(
      from: fullFrom,
      to: now,
      preset: ReportDateRangePreset.full,
    );
  }

  void applyPreset(ReportDateRangePreset next) {
    final DateTime now = DateTime.now();
    preset = next;
    switch (next) {
      case ReportDateRangePreset.today:
        from = todayStart(now);
        to = todayStart(now);
      case ReportDateRangePreset.full:
        from = fullFrom;
        to = now;
      case ReportDateRangePreset.custom:
        break;
    }
  }

  String get periodLabel => switch (preset) {
        ReportDateRangePreset.today => 'Today (${formatShortDate(from)})',
        ReportDateRangePreset.full => 'Full report',
        ReportDateRangePreset.custom =>
          '${formatShortDate(from)} - ${formatShortDate(to)}',
      };

  ReportFilterState copy() => ReportFilterState(
        from: from,
        to: to,
        preset: preset,
        branchId: branchId,
        userId: userId,
        userName: userName,
        categoryId: categoryId,
        itemId: itemId,
        paymentLabel: paymentLabel,
        source: source,
      );

  /// Screen + print title suffix, e.g. `Ticket Booking`.
  String get sourceScopeLabel => source?.label ?? 'All (Ticket + Food)';

  /// ` · User: Ali` when a user filter is active, otherwise empty.
  String get userScopeSuffix =>
      userId == null ? '' : ' · User: ${userName ?? userId}';

  bool matchesSource(OrderSource orderSource) =>
      source == null || source == orderSource;
}

/// Always-visible Today / Full chips — drives screen data and exports.
class ReportDateRangeBar extends StatelessWidget {
  const ReportDateRangeBar({
    super.key,
    required this.filters,
    required this.onChanged,
  });

  final ReportFilterState filters;
  final ValueChanged<ReportFilterState> onChanged;

  void _select(ReportDateRangePreset preset) {
    final ReportFilterState next = filters.copy();
    next.applyPreset(preset);
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return ReportCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: <Widget>[
          Text(
            'Report range:',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppUi.ink(context),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                ChoiceChip(
                  label: const Text('Today'),
                  selected: filters.preset == ReportDateRangePreset.today,
                  onSelected: (_) => _select(ReportDateRangePreset.today),
                ),
                ChoiceChip(
                  label: const Text('Full Report'),
                  selected: filters.preset == ReportDateRangePreset.full,
                  onSelected: (_) => _select(ReportDateRangePreset.full),
                ),
                if (filters.preset == ReportDateRangePreset.custom)
                  ChoiceChip(
                    label: Text(filters.periodLabel),
                    selected: true,
                    onSelected: (_) {},
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Always-visible Ticket / Food chips — screen data and print use the same filter.
class ReportSourceFilterBar extends StatelessWidget {
  const ReportSourceFilterBar({
    super.key,
    required this.filters,
    required this.onChanged,
  });

  final ReportFilterState filters;
  final ValueChanged<ReportFilterState> onChanged;

  void _select(OrderSource? source) {
    final ReportFilterState next = filters.copy();
    next.source = source;
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return ReportCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: <Widget>[
          Text(
            'Sale type:',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppUi.ink(context),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                ChoiceChip(
                  label: const Text('All'),
                  selected: filters.source == null,
                  onSelected: (_) => _select(null),
                ),
                ChoiceChip(
                  label: Text(OrderSource.ticketBooking.label),
                  selected: filters.source == OrderSource.ticketBooking,
                  onSelected: (_) => _select(OrderSource.ticketBooking),
                ),
                ChoiceChip(
                  label: Text(OrderSource.foodPos.label),
                  selected: filters.source == OrderSource.foodPos,
                  onSelected: (_) => _select(OrderSource.foodPos),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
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
      next.preset = ReportDateRangePreset.custom;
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
            subtitle:
                'Use Today or Full Report, or set a custom From / To date.',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              ChoiceChip(
                label: const Text('Today'),
                selected: filters.preset == ReportDateRangePreset.today,
                onSelected: (_) {
                  final ReportFilterState next = filters.copy();
                  next.applyPreset(ReportDateRangePreset.today);
                  onChanged(next);
                },
              ),
              ChoiceChip(
                label: const Text('Full Report'),
                selected: filters.preset == ReportDateRangePreset.full,
                onSelected: (_) {
                  final ReportFilterState next = filters.copy();
                  next.applyPreset(ReportDateRangePreset.full);
                  onChanged(next);
                },
              ),
            ],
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
                  onChanged: (String? v) => _update((ReportFilterState s) {
                    s.userId = v;
                    s.userName = null;
                    for (final StaffUser u in users) {
                      if (u.id == v) s.userName = u.displayName;
                    }
                  }),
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
                      final OrderSource? source = filters.source;
                      final ReportFilterState next =
                          ReportFilterState.last7Days();
                      next.source = source;
                      onChanged(next);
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

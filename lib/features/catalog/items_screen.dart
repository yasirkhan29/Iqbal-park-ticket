import 'package:flutter/material.dart';

import '../../core/widgets/shared_widgets.dart';
import '../../models/category.dart';
import '../../models/item.dart';
import '../../providers/app_controller.dart';
import '../reports/report_layout.dart';

/// Read-only Items list. Data comes from server, so no CRUD in this app.
class ItemsScreen extends StatefulWidget {
  const ItemsScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<ItemsScreen> createState() => _ItemsScreenState();
}

class _ItemsScreenState extends State<ItemsScreen> {
  String _query = '';
  String? _categoryId;

  @override
  Widget build(BuildContext context) {
    final List<Item> filtered = widget.controller.items.where((Item i) {
      if (_categoryId != null && i.categoryId != _categoryId) return false;
      if (_query.isEmpty) return true;
      return i.name.toLowerCase().contains(_query.toLowerCase());
    }).toList();

    return ReportPageBody(
      children: <Widget>[
        const ReportPageHeader(
          title: 'Items',
          subtitle:
              'Read-only catalog of rides and passes. Managed on the server.',
          icon: Icons.inventory_2_outlined,
        ),
        ReportStatsRow(
          items: <ReportStatItem>[
            ReportStatItem(
              label: 'Total Items',
              value: '${widget.controller.items.length}',
              icon: Icons.inventory_2_outlined,
              accent: const Color(0xFF5CD6FF),
            ),
            ReportStatItem(
              label: 'Active',
              value:
                  '${widget.controller.items.where((Item i) => i.isActive).length}',
              icon: Icons.check_circle_outline,
              accent: const Color(0xFF2ED47A),
            ),
            ReportStatItem(
              label: 'Showing',
              value: '${filtered.length}',
              icon: Icons.filter_alt_outlined,
              accent: const Color(0xFFFFB155),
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
                subtitle: 'Search by name or filter by category.',
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints c) {
                  final bool stacked = c.maxWidth < 640;
                  final Widget search = TextField(
                    onChanged: (String v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Search items',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: alpha(Colors.white, 0.08),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  );
                  final Widget category = Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: alpha(Colors.white, 0.08),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String?>(
                        value: _categoryId,
                        isExpanded: true,
                        hint: const Text('All Categories'),
                        items: <DropdownMenuItem<String?>>[
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('All Categories'),
                          ),
                          ...widget.controller.categories.map(
                            (ItemCategory c) => DropdownMenuItem<String?>(
                              value: c.id,
                              child: Text(c.name),
                            ),
                          ),
                        ],
                        onChanged: (String? v) =>
                            setState(() => _categoryId = v),
                      ),
                    ),
                  );
                  if (stacked) {
                    return Column(
                      children: <Widget>[
                        search,
                        const SizedBox(height: 10),
                        category,
                      ],
                    );
                  }
                  return Row(
                    children: <Widget>[
                      Expanded(flex: 2, child: search),
                      const SizedBox(width: 12),
                      Expanded(child: category),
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
                title: 'Catalog',
                subtitle: filtered.isEmpty
                    ? 'No items match filters'
                    : '${filtered.length} items',
              ),
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                const ReportEmptyState(message: 'No items found.')
              else ...<Widget>[
                const Row(
                  children: <Widget>[
                    ReportTh('Item', flex: 3),
                    ReportTh('Category', flex: 2),
                    ReportTh('Price', end: true, flex: 2),
                    ReportTh('Status', end: true, flex: 1),
                  ],
                ),
                Divider(height: 16, color: alpha(Colors.white, 0.16)),
                ...filtered.map((Item i) {
                  final ItemCategory cat =
                      widget.controller.categories.firstWhere(
                    (ItemCategory c) => c.id == i.categoryId,
                    orElse: () => widget.controller.categories.first,
                  );
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          flex: 3,
                          child: Row(
                            children: <Widget>[
                              _ItemThumb(item: i),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  i.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(flex: 2, child: Text(cat.name)),
                        Expanded(
                          flex: 2,
                          child: Text(
                            'PKR ${i.price.toStringAsFixed(0)}',
                            textAlign: TextAlign.right,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Expanded(
                          flex: 1,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: StatusPill(
                              label: i.isActive ? 'Active' : 'Off',
                              color: i.isActive
                                  ? const Color(0xFF2ED47A)
                                  : const Color(0xFFFF6B6B),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ItemThumb extends StatelessWidget {
  const _ItemThumb({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: 40,
        height: 40,
        child: item.imageUrl.isEmpty
            ? ColoredBox(
                color: alpha(item.accent, 0.35),
                child: Icon(
                  Icons.image_outlined,
                  size: 18,
                  color: item.accent,
                ),
              )
            : Image.network(
                item.imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => ColoredBox(
                  color: alpha(item.accent, 0.35),
                  child: Icon(
                    Icons.broken_image_outlined,
                    size: 18,
                    color: item.accent,
                  ),
                ),
                loadingBuilder: (
                  BuildContext context,
                  Widget child,
                  ImageChunkEvent? progress,
                ) {
                  if (progress == null) return child;
                  return ColoredBox(
                    color: alpha(item.accent, 0.2),
                    child: const Center(
                      child: SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

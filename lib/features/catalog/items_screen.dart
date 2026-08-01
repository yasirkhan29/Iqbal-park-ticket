import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/widgets/glass_button.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/category.dart';
import '../../models/item.dart';
import '../../providers/app_controller.dart';
import '../reports/report_layout.dart';

/// Per-user Items catalog (read-only in UI; mutations kept but hidden).
class ItemsScreen extends StatefulWidget {
  const ItemsScreen({
    super.key,
    required this.controller,
    this.showFilters = false,
  });

  final AppController controller;

  /// Controlled by the shell app bar filter icon.
  final bool showFilters;

  @override
  State<ItemsScreen> createState() => _ItemsScreenState();
}

class _ItemsScreenState extends State<ItemsScreen> {
  /// Flip to `true` to restore Add / Edit / Delete controls.
  static const bool _mutationsEnabled = false;

  String _query = '';
  String? _categoryId;

  Future<void> _openEditor(BuildContext context, {Item? existing}) async {
    final _ItemFormResult? result = await showGlassDialog<_ItemFormResult>(
      context: context,
      builder: (BuildContext dialogCtx) {
        return _ItemEditorDialog(
          existing: existing,
          categories: widget.controller.categories,
        );
      },
    );
    if (result == null || !context.mounted) return;

    try {
      if (existing == null) {
        widget.controller.addItem(
          name: result.name,
          categoryId: result.categoryId,
          price: result.price,
          isActive: result.isActive,
        );
        if (context.mounted) {
          showGlassSnackBar(context, 'Item created.');
        }
      } else {
        widget.controller.updateItem(
          existing.copyWith(
            name: result.name,
            categoryId: result.categoryId,
            price: result.price,
            isActive: result.isActive,
          ),
        );
        if (context.mounted) {
          showGlassSnackBar(context, 'Item updated.');
        }
      }
    } catch (error) {
      if (context.mounted) {
        showGlassSnackBar(context, '$error', error: true);
      }
    }
  }

  Future<void> _confirmDelete(BuildContext context, Item item) async {
    final bool? ok = await showGlassConfirmDialog(
      context,
      title: 'Delete item?',
      message: 'Delete "${item.name}"? This only removes it from your catalog.',
      confirmLabel: 'Delete',
      destructive: true,
      icon: Icons.delete_outline,
    );
    if (ok != true) return;
    final bool deleted = widget.controller.deleteItem(item.id);
    if (!context.mounted) return;
    showGlassSnackBar(
      context,
      deleted ? 'Item deleted.' : 'Could not delete item.',
      error: !deleted,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, _) {
        final List<Item> filtered = widget.controller.items.where((Item i) {
          if (_categoryId != null && i.categoryId != _categoryId) return false;
          if (_query.isEmpty) return true;
          return i.name.toLowerCase().contains(_query.toLowerCase());
        }).toList();

        return ReportPageBody(
          children: <Widget>[
            if (widget.showFilters)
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
                            fillColor: AppUi.fillStrong(context),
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
                            color: AppUi.fillStrong(context),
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
                    title: 'My Catalog',
                    subtitle: filtered.isEmpty ? 'No items found' : '',
                    trailing: _mutationsEnabled
                        ? GlassButton.icon(
                            label: 'Add',
                            icon: Icons.add,
                            compact: true,
                            onPressed: () => _openEditor(context),
                          )
                        : null,
                  ),
                  const SizedBox(height: 12),
                  if (filtered.isEmpty)
                    const ReportEmptyState(message: 'No items found.')
                  else ...<Widget>[
                    Row(
                      children: <Widget>[
                        const ReportTh('Item', flex: 3),
                        const ReportTh('Category', flex: 2),
                        const ReportTh('Price', end: true, flex: 2),
                        if (_mutationsEnabled)
                          const ReportTh('Actions', end: true, flex: 2),
                      ],
                    ),
                    Divider(height: 16, color: AppUi.border(context)),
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
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (_mutationsEnabled)
                              Expanded(
                                flex: 2,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: <Widget>[
                                    IconButton(
                                      tooltip: 'Edit',
                                      onPressed: () =>
                                          _openEditor(context, existing: i),
                                      icon: const Icon(Icons.edit_outlined),
                                    ),
                                    IconButton(
                                      tooltip: 'Delete',
                                      onPressed: () =>
                                          _confirmDelete(context, i),
                                      icon: Icon(
                                        Icons.delete_outline,
                                        color: AppUi.danger,
                                      ),
                                    ),
                                  ],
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
      },
    );
  }
}

class _ItemFormResult {
  const _ItemFormResult({
    required this.name,
    required this.categoryId,
    required this.price,
    required this.isActive,
  });

  final String name;
  final String categoryId;
  final double price;
  final bool isActive;
}

class _ItemEditorDialog extends StatefulWidget {
  const _ItemEditorDialog({
    this.existing,
    required this.categories,
  });

  final Item? existing;
  final List<ItemCategory> categories;

  @override
  State<_ItemEditorDialog> createState() => _ItemEditorDialogState();
}

class _ItemEditorDialogState extends State<_ItemEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;
  late String _categoryId;
  late bool _isActive;

  @override
  void initState() {
    super.initState();
    final Item? existing = widget.existing;
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _priceCtrl = TextEditingController(
      text: existing != null ? existing.price.toStringAsFixed(0) : '',
    );
    _categoryId = existing?.categoryId ??
        (widget.categories.isNotEmpty ? widget.categories.first.id : '');
    _isActive = existing?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (_nameCtrl.text.trim().isEmpty) {
      showGlassSnackBar(context, 'Item name is required.', error: true);
      return;
    }
    if (_categoryId.isEmpty) {
      showGlassSnackBar(context, 'Category is required.', error: true);
      return;
    }
    final double? price = double.tryParse(_priceCtrl.text.trim());
    if (price == null || price < 0) {
      showGlassSnackBar(context, 'Enter a valid price.', error: true);
      return;
    }
    Navigator.of(context).pop(
      _ItemFormResult(
        name: _nameCtrl.text,
        categoryId: _categoryId,
        price: price,
        isActive: _isActive,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GlassPane(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 480,
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                widget.existing == null ? 'Add Item' : 'Edit Item',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppUi.ink(context),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _nameCtrl,
                style: TextStyle(color: AppUi.ink(context)),
                decoration: InputDecoration(
                  labelText: 'Item name *',
                  labelStyle: TextStyle(color: AppUi.muted(context)),
                  prefixIcon: Icon(
                    Icons.inventory_2_outlined,
                    color: AppUi.muted(context),
                  ),
                  filled: true,
                  fillColor: AppUi.fill(context),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: AppUi.border(context)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide:
                        const BorderSide(color: AppUi.accent, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: AppUi.fill(context),
                  border: Border.all(color: AppUi.border(context)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _categoryId.isEmpty ? null : _categoryId,
                    isExpanded: true,
                    hint: const Text('Category *'),
                    items: widget.categories
                        .map(
                          (ItemCategory c) => DropdownMenuItem<String>(
                            value: c.id,
                            child: Text(c.name),
                          ),
                        )
                        .toList(),
                    onChanged: (String? v) {
                      if (v == null) return;
                      setState(() => _categoryId = v);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _priceCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                style: TextStyle(color: AppUi.ink(context)),
                decoration: InputDecoration(
                  labelText: 'Price (PKR) *',
                  labelStyle: TextStyle(color: AppUi.muted(context)),
                  prefixIcon: Icon(
                    Icons.payments_outlined,
                    color: AppUi.muted(context),
                  ),
                  filled: true,
                  fillColor: AppUi.fill(context),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: AppUi.border(context)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide:
                        const BorderSide(color: AppUi.accent, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Active',
                  style: TextStyle(color: AppUi.ink(context)),
                ),
                value: _isActive,
                onChanged: (bool v) => setState(() => _isActive = v),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: GlassButton(
                      label: 'Cancel',
                      tone: GlassButtonTone.secondary,
                      expand: true,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GlassButton(
                      label: widget.existing == null ? 'Create' : 'Save',
                      icon: Icons.check,
                      expand: true,
                      onPressed: _submit,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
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

import 'package:flutter/material.dart';

import '../../core/widgets/glass_button.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/branch.dart';
import '../../providers/app_controller.dart';
import '../reports/report_layout.dart';

/// Branches directory with create / edit / delete.
class BranchesScreen extends StatelessWidget {
  const BranchesScreen({super.key, required this.controller});
  final AppController controller;

  Future<void> _openEditor(
    BuildContext context, {
    Branch? existing,
  }) async {
    final _BranchFormResult? result = await showGlassDialog<_BranchFormResult>(
      context: context,
      builder: (BuildContext dialogCtx) {
        return _BranchEditorDialog(existing: existing);
      },
    );

    if (result == null || !context.mounted) return;

    try {
      if (existing == null) {
        controller.addBranch(
          name: result.name,
          city: result.city,
          address: result.address,
          phone: result.phone,
        );
        if (context.mounted) {
          showGlassSnackBar(context, 'Branch created.');
        }
      } else {
        controller.updateBranch(
          existing.copyWith(
            name: result.name,
            city: result.city,
            address: result.address,
            phone: result.phone,
          ),
        );
        if (context.mounted) {
          showGlassSnackBar(context, 'Branch updated.');
        }
      }
    } catch (error) {
      if (context.mounted) {
        showGlassSnackBar(context, '$error', error: true);
      }
    }
  }

  Future<void> _confirmDelete(BuildContext context, Branch branch) async {
    if (controller.branches.length <= 1) {
      showGlassSnackBar(
        context,
        'At least one branch is required.',
        error: true,
      );
      return;
    }
    final bool? ok = await showGlassConfirmDialog(
      context,
      title: 'Delete branch?',
      message:
          'Delete "${branch.name}"? Ticket sequence for this branch stays in storage, but the branch will be removed from the list.',
      confirmLabel: 'Delete',
      destructive: true,
      icon: Icons.delete_outline,
    );
    if (ok != true) return;
    final bool deleted = controller.deleteBranch(branch.id);
    if (!context.mounted) return;
    showGlassSnackBar(
      context,
      deleted ? 'Branch deleted.' : 'Could not delete branch.',
      error: !deleted,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, _) {
        return ReportPageBody(
          children: <Widget>[
            ReportPageHeader(
              title: 'Branches',
              subtitle:
                  'Create, edit, or delete branches. Tap a card to set it active.',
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
                    subtitle:
                        'Active branch is used on new orders and receipts',
                    trailing: GlassButton.icon(
                      label: 'Add',
                      icon: Icons.add,
                      compact: true,
                      onPressed: () => _openEditor(context),
                    ),
                  ),
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints c) {
                      final int cols = c.maxWidth > 1100
                          ? 3
                          : c.maxWidth > 700
                              ? 2
                              : 1;
                      const double gap = 12;
                      final double w = cols == 1
                          ? c.maxWidth
                          : (c.maxWidth - gap * (cols - 1)) / cols;

                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: controller.branches.map((Branch b) {
                          final bool active =
                              b.id == controller.currentBranchId;
                          return SizedBox(
                            width: w,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => controller.setBranch(b.id),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  color: active
                                      ? alpha(const Color(0xFF2ED47A), 0.12)
                                      : AppUi.fill(context),
                                  border: Border.all(
                                    color: active
                                        ? alpha(const Color(0xFF2ED47A), 0.45)
                                        : AppUi.border(context),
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
                                            borderRadius:
                                                BorderRadius.circular(10),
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
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                              color: AppUi.ink(context),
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
                                    _infoRow(
                                      context,
                                      Icons.location_city,
                                      b.city.isEmpty ? '—' : b.city,
                                    ),
                                    const SizedBox(height: 6),
                                    _infoRow(
                                      context,
                                      Icons.map_outlined,
                                      b.address.isEmpty ? '—' : b.address,
                                    ),
                                    if (b.phone.isNotEmpty) ...<Widget>[
                                      const SizedBox(height: 6),
                                      _infoRow(
                                        context,
                                        Icons.phone_outlined,
                                        b.phone,
                                      ),
                                    ],
                                    const SizedBox(height: 12),
                                    Row(
                                      children: <Widget>[
                                        GlassButton(
                                          label: 'Edit',
                                          icon: Icons.edit_outlined,
                                          tone: GlassButtonTone.secondary,
                                          compact: true,
                                          onPressed: () => _openEditor(
                                            context,
                                            existing: b,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        GlassButton(
                                          label: 'Delete',
                                          icon: Icons.delete_outline,
                                          tone: GlassButtonTone.danger,
                                          compact: true,
                                          onPressed: () =>
                                              _confirmDelete(context, b),
                                        ),
                                      ],
                                    ),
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
      },
    );
  }

  Widget _infoRow(BuildContext context, IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 16, color: AppUi.muted(context)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 13, color: AppUi.muted(context)),
          ),
        ),
      ],
    );
  }
}

class _BranchFormResult {
  const _BranchFormResult({
    required this.name,
    required this.city,
    required this.address,
    required this.phone,
  });

  final String name;
  final String city;
  final String address;
  final String phone;
}

class _BranchEditorDialog extends StatefulWidget {
  const _BranchEditorDialog({this.existing});

  final Branch? existing;

  @override
  State<_BranchEditorDialog> createState() => _BranchEditorDialogState();
}

class _BranchEditorDialogState extends State<_BranchEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _phoneCtrl;

  @override
  void initState() {
    super.initState();
    final Branch? existing = widget.existing;
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _cityCtrl = TextEditingController(text: existing?.city ?? '');
    _addressCtrl = TextEditingController(text: existing?.address ?? '');
    _phoneCtrl = TextEditingController(text: existing?.phone ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _cityCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (_nameCtrl.text.trim().isEmpty) {
      showGlassSnackBar(
        context,
        'Branch name is required.',
        error: true,
      );
      return;
    }
    Navigator.of(context).pop(
      _BranchFormResult(
        name: _nameCtrl.text,
        city: _cityCtrl.text,
        address: _addressCtrl.text,
        phone: _phoneCtrl.text,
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
                widget.existing == null ? 'Create Branch' : 'Edit Branch',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppUi.ink(context),
                ),
              ),
              const SizedBox(height: 14),
              _field(context, _nameCtrl, 'Branch name *', Icons.store_outlined),
              const SizedBox(height: 10),
              _field(
                context,
                _cityCtrl,
                'City',
                Icons.location_city_outlined,
              ),
              const SizedBox(height: 10),
              _field(context, _addressCtrl, 'Address', Icons.map_outlined),
              const SizedBox(height: 10),
              _field(context, _phoneCtrl, 'Phone', Icons.phone_outlined),
              const SizedBox(height: 16),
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

  static Widget _field(
    BuildContext context,
    TextEditingController controller,
    String label,
    IconData icon,
  ) {
    return TextField(
      controller: controller,
      style: TextStyle(color: AppUi.ink(context)),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: AppUi.muted(context)),
        prefixIcon: Icon(icon, color: AppUi.muted(context)),
        filled: true,
        fillColor: AppUi.fill(context),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppUi.border(context)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppUi.accent, width: 1.5),
        ),
      ),
    );
  }
}

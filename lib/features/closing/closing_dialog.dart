import 'package:flutter/material.dart';

import '../../core/widgets/glass_button.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/denomination.dart';
import '../../providers/app_controller.dart';

/// Ask the operator whether they are checking out.
///
/// If YES → open the [_CashCountDialog] and record the closing.
/// If NO  → just log out (no closing recorded).
///
/// Returns true if the user completed a closing, false if they simply logged
/// out, or null if they cancelled.
Future<bool?> showLogoutFlow(
  BuildContext context,
  AppController controller,
) async {
  final _LogoutChoice? choice = await showGlassActionDialog<_LogoutChoice>(
    context: context,
    title: 'Ending session',
    message:
        'Are you checking out (closing shift), or just logging out for now?',
    icon: Icons.logout_rounded,
    actions: const <GlassDialogAction<_LogoutChoice>>[
      GlassDialogAction<_LogoutChoice>(
        label: 'Cancel',
        value: _LogoutChoice.cancel,
      ),
      GlassDialogAction<_LogoutChoice>(
        label: 'Just Logout',
        value: _LogoutChoice.logoutOnly,
      ),
      GlassDialogAction<_LogoutChoice>(
        label: 'Checkout',
        value: _LogoutChoice.checkout,
        isPrimary: true,
        icon: Icons.savings_outlined,
      ),
    ],
  );

  if (choice == null || choice == _LogoutChoice.cancel) return null;

  if (choice == _LogoutChoice.logoutOnly) {
    return false;
  }

  if (!context.mounted) return false;
  final bool completed = await _openCashCountDialog(context, controller);
  return completed;
}

enum _LogoutChoice { cancel, logoutOnly, checkout }

Future<bool> _openCashCountDialog(
  BuildContext context,
  AppController controller,
) async {
  final Map<int, TextEditingController> ctrls = <int, TextEditingController>{
    for (final Denomination d in controller.denominations)
      d.value: TextEditingController(text: '0'),
  };
  final TextEditingController notesCtrl = TextEditingController();
  bool submitted = false;

  await showGlassDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext dialogCtx) {
      return StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setState) {
          // Deliberately NOT showing the system-computed total here –
          // we want the operator's blind cash count.
          int noteCount = 0;
          for (final Denomination d in controller.denominations) {
            noteCount += int.tryParse(ctrls[d.value]!.text) ?? 0;
          }

          return GlassPane(
            padding: const EdgeInsets.all(18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520, maxHeight: 640),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.savings_outlined,
                        color: Color(0xFF2ED47A),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Cash Closing',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.of(dialogCtx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Enter the number of notes for each denomination.\n'
                    'Totals are hidden here — check the Closing Report afterwards.',
                    style: TextStyle(color: alpha(Colors.white, 0.7)),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView(
                      children: controller.denominations
                          .map(
                            (Denomination d) =>
                                _row(d, ctrls[d.value]!, setState),
                          )
                          .toList(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: notesCtrl,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Notes (optional)',
                      labelStyle: TextStyle(color: alpha(Colors.white, 0.7)),
                      filled: true,
                      fillColor: alpha(Colors.white, 0.06),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide:
                            BorderSide(color: alpha(Colors.white, 0.12)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide:
                            const BorderSide(color: Color(0xFF2ED47A)),
                      ),
                      isDense: true,
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Total notes counted: $noteCount',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 10),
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
                      const SizedBox(width: 10),
                      Expanded(
                        child: GlassButton(
                          label: 'Submit Closing',
                          icon: Icons.check,
                          expand: true,
                          onPressed: () {
                            final List<DenominationCount> counts =
                                controller.denominations
                                    .map((Denomination d) {
                              final int c =
                                  int.tryParse(ctrls[d.value]!.text) ?? 0;
                              return DenominationCount(
                                value: d.value,
                                count: c,
                              );
                            }).toList();
                            controller.recordClosing(
                              counts: counts,
                              notes: notesCtrl.text.trim(),
                            );
                            submitted = true;
                            Navigator.of(dialogCtx).pop();
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  return submitted;
}

Widget _row(
  Denomination d,
  TextEditingController ctrl,
  void Function(void Function()) setState,
) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: <Widget>[
        SizedBox(
          width: 90,
          child: Text(
            d.label,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
        const Text('×', style: TextStyle(color: Colors.white)),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: alpha(Colors.white, 0.06),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: alpha(Colors.white, 0.12)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFF2ED47A)),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          icon: const Icon(Icons.remove_circle_outline, color: Colors.white),
          onPressed: () {
            final int v = (int.tryParse(ctrl.text) ?? 0) - 1;
            ctrl.text = (v < 0 ? 0 : v).toString();
            setState(() {});
          },
        ),
        IconButton(
          icon: const Icon(Icons.add_circle_outline, color: Colors.white),
          onPressed: () {
            final int v = (int.tryParse(ctrl.text) ?? 0) + 1;
            ctrl.text = v.toString();
            setState(() {});
          },
        ),
      ],
    ),
  );
}

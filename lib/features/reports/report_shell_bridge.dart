import 'package:flutter/foundation.dart';

/// Lets report screens expose filter / export / add actions to the shell app bar.
class ReportShellBridge extends ChangeNotifier {
  bool showFilters = false;
  bool supportsFilters = false;
  bool busy = false;
  bool get hasExport => _onAction != null;
  bool get hasAddReport => _onAddReport != null;

  Object? _owner;
  Future<void> Function(String action)? _onAction;
  VoidCallback? _onAddReport;

  void configure({
    required Object owner,
    required bool supportsFilters,
    required Future<void> Function(String action) onAction,
    VoidCallback? onAddReport,
  }) {
    final bool changed = !identical(_owner, owner) ||
        this.supportsFilters != supportsFilters ||
        !identical(_onAction, onAction) ||
        !identical(_onAddReport, onAddReport);
    _owner = owner;
    this.supportsFilters = supportsFilters;
    _onAction = onAction;
    _onAddReport = onAddReport;
    if (changed) notifyListeners();
  }

  void clear(Object owner) {
    if (!identical(_owner, owner)) return;
    _owner = null;
    supportsFilters = false;
    _onAction = null;
    _onAddReport = null;
    showFilters = false;
    busy = false;
    notifyListeners();
  }

  void toggleFilters() {
    if (!supportsFilters) return;
    showFilters = !showFilters;
    notifyListeners();
  }

  void setBusy(bool value) {
    if (busy == value) return;
    busy = value;
    notifyListeners();
  }

  void addReport() {
    _onAddReport?.call();
  }

  Future<void> runAction(String action) async {
    final Future<void> Function(String action)? handler = _onAction;
    if (handler == null || busy) return;
    await handler(action);
  }
}

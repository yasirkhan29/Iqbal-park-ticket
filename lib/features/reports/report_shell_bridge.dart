import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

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
  bool _notifyScheduled = false;

  void _notifySafe() {
    if (_notifyScheduled) return;
    _notifyScheduled = true;
    final SchedulerPhase phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      _notifyScheduled = false;
      notifyListeners();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _notifyScheduled = false;
      notifyListeners();
    });
  }

  void configure({
    required Object owner,
    required bool supportsFilters,
    required Future<void> Function(String action) onAction,
    VoidCallback? onAddReport,
  }) {
    final bool hadAdd = _onAddReport != null;
    final bool willHaveAdd = onAddReport != null;
    final bool changed = !identical(_owner, owner) ||
        this.supportsFilters != supportsFilters ||
        !identical(_onAction, onAction) ||
        hadAdd != willHaveAdd;
    _owner = owner;
    this.supportsFilters = supportsFilters;
    _onAction = onAction;
    // Always refresh the callback; only notify when enabled-state changes.
    _onAddReport = onAddReport;
    if (changed) _notifySafe();
  }

  void clear(Object owner) {
    if (!identical(_owner, owner)) return;
    _owner = null;
    supportsFilters = false;
    _onAction = null;
    _onAddReport = null;
    showFilters = false;
    busy = false;
    _notifySafe();
  }

  void toggleFilters() {
    if (!supportsFilters) return;
    showFilters = !showFilters;
    _notifySafe();
  }

  void setBusy(bool value) {
    if (busy == value) return;
    busy = value;
    _notifySafe();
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

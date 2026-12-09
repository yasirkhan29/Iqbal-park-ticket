import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:printing/printing.dart';

import '../core/local/hive_boxes.dart';
import '../core/local/hive_database.dart';
import '../core/services/cable_receipt_pdf.dart';
import '../core/services/thermal_receipt_builder.dart';
import '../core/services/windows_print_queue.dart';
import '../models/printer_config.dart';

/// Discovers, persists, and drives Bluetooth or cable/USB thermal printers.
class PrinterProvider extends ChangeNotifier {
  static const String _metaKey = 'thermal_printer_config';

  PrinterConfig _config = const PrinterConfig();
  List<DiscoveredPrinter> _devices = <DiscoveredPrinter>[];
  bool _scanning = false;
  bool _connecting = false;
  bool _printing = false;
  bool _connected = false;
  String? _statusMessage;
  String? _lastError;

  PrinterConfig get config => _config;
  List<DiscoveredPrinter> get devices =>
      List<DiscoveredPrinter>.unmodifiable(_devices);
  bool get scanning => _scanning;
  bool get connecting => _connecting;
  bool get printing => _printing;
  bool get connected => _connected;
  bool get hasPrinter => _config.isConfigured;
  bool get isPreviewMode => _config.isPreviewMode;
  bool get isPrinterMode => _config.isPrinterMode;
  /// True when receipts should be sent to hardware.
  bool get shouldPrint => _config.isPrinterMode && _config.isConfigured;
  String get printerLabel => _config.displayName;
  String? get statusMessage => _statusMessage;
  String? get lastError => _lastError;

  Future<void> load() async {
    try {
      final dynamic raw = HiveDatabase.box(HiveBoxes.meta).get(_metaKey);
      if (raw is String && raw.isNotEmpty) {
        _config = PrinterConfig.fromJson(
          Map<String, dynamic>.from(jsonDecode(raw) as Map),
        );
      } else if (raw is Map) {
        _config = PrinterConfig.fromJson(Map<String, dynamic>.from(raw));
      }
      if (_config.isPreviewMode) {
        _connected = false;
        _statusMessage = 'Preview mode — receipts show only, no printing';
      } else if (_config.isBluetooth && _config.isConfigured) {
        try {
          _connected = await PrintBluetoothThermal.connectionStatus;
        } catch (_) {
          _connected = false;
        }
        _statusMessage =
            'Selected (${_config.connectionType.label}): ${_config.displayName}';
      } else if (_config.isCable && _config.isConfigured) {
        _connected = true;
        _statusMessage =
            'Selected (${_config.connectionType.label}): ${_config.displayName}';
      } else {
        _connected = false;
        _statusMessage = 'Printer mode — select a Bluetooth or cable printer';
      }
    } catch (error) {
      debugPrint('PrinterProvider.load: $error');
      _statusMessage = 'Could not load printer settings';
    }
    notifyListeners();
  }

  Future<void> _persist() async {
    await HiveDatabase.box(HiveBoxes.meta).put(
      _metaKey,
      jsonEncode(_config.toJson()),
    );
  }

  Future<void> setOutputMode(PrinterOutputMode mode) async {
    if (_config.outputMode == mode) return;
    if (mode == PrinterOutputMode.preview) {
      try {
        if (_config.isBluetooth) {
          await PrintBluetoothThermal.disconnect;
        }
      } catch (_) {}
      _connected = false;
      _devices = <DiscoveredPrinter>[];
    }
    _config = _config.copyWith(outputMode: mode);
    await _persist();
    _lastError = null;
    _statusMessage = mode == PrinterOutputMode.preview
        ? 'Preview mode — receipts show only, no printing'
        : 'Printer mode — choose Bluetooth or Cable / USB';
    notifyListeners();
  }

  Future<void> setConnectionType(PrinterConnectionType type) async {
    if (_config.connectionType == type) return;
    // Switching type clears the selected printer — different address formats.
    try {
      if (_config.isBluetooth) {
        await PrintBluetoothThermal.disconnect;
      }
    } catch (_) {}
    _connected = false;
    _devices = <DiscoveredPrinter>[];
    _config = _config.copyWith(
      connectionType: type,
      address: '',
      name: '',
    );
    await _persist();
    _lastError = null;
    _statusMessage = type == PrinterConnectionType.bluetooth
        ? 'Bluetooth mode — scan paired printers'
        : 'Cable mode — scan installed system printers';
    notifyListeners();
  }

  Future<void> setAutoCut(bool value) async {
    _config = _config.copyWith(autoCut: value);
    await _persist();
    notifyListeners();
  }

  Future<void> setPrintLogo(bool value) async {
    _config = _config.copyWith(printLogo: value);
    await _persist();
    notifyListeners();
  }

  Future<void> setShowPrintPopup(bool value) async {
    _config = _config.copyWith(showPrintPopup: value);
    await _persist();
    notifyListeners();
  }

  Future<void> setPaperWidthMm(int mm) async {
    _config = _config.copyWith(paperWidthMm: mm == 58 ? 58 : 80);
    await _persist();
    notifyListeners();
  }

  Future<void> setLeftMarginMm(int mm) async {
    _config = _config.copyWith(
      leftMarginMm: mm.clamp(0, PrinterConfig.maxLeftMarginMm),
    );
    await _persist();
    notifyListeners();
  }

  Future<void> setTicketTitle(String title) async {
    final String cleaned = title.trim();
    _config = _config.copyWith(
      ticketTitle: cleaned.isEmpty
          ? PrinterConfig.defaultTicketTitle
          : cleaned,
    );
    await _persist();
    notifyListeners();
  }

  Future<bool> ensureBluetoothReady() async {
    try {
      final bool granted =
          await PrintBluetoothThermal.isPermissionBluetoothGranted;
      if (!granted) {
        _lastError = 'Bluetooth permission is required';
        _statusMessage = _lastError;
        notifyListeners();
        return false;
      }
      final bool enabled = await PrintBluetoothThermal.bluetoothEnabled;
      if (!enabled) {
        _lastError = 'Turn on Bluetooth to use the thermal printer';
        _statusMessage = _lastError;
        notifyListeners();
        return false;
      }
      return true;
    } catch (error) {
      debugPrint('PrinterProvider.ensureBluetoothReady: $error');
      return true;
    }
  }

  Future<void> refreshDevices() async {
    _scanning = true;
    _lastError = null;
    _statusMessage = _config.isBluetooth
        ? 'Looking for paired Bluetooth printers…'
        : 'Looking for cable / USB printers…';
    notifyListeners();
    try {
      if (_config.isBluetooth) {
        await _scanBluetooth();
      } else {
        await _scanCable();
      }
    } catch (error) {
      _lastError = 'Scan failed: $error';
      _statusMessage = _lastError;
      _devices = <DiscoveredPrinter>[];
    } finally {
      _scanning = false;
      notifyListeners();
    }
  }

  Future<void> _scanBluetooth() async {
    final bool ready = await ensureBluetoothReady();
    if (!ready && defaultTargetPlatform == TargetPlatform.android) {
      _devices = <DiscoveredPrinter>[];
      return;
    }
    final List<BluetoothInfo> paired =
        await PrintBluetoothThermal.pairedBluetooths;
    _devices = paired
        .map(
          (BluetoothInfo d) => DiscoveredPrinter(
            id: d.macAdress,
            name: d.name.isEmpty ? 'Unknown device' : d.name,
            type: PrinterConnectionType.bluetooth,
            detail: d.macAdress,
          ),
        )
        .toList();
    _statusMessage = _devices.isEmpty
        ? 'No paired Bluetooth devices. Pair the printer in system settings first.'
        : 'Found ${_devices.length} Bluetooth device(s)';
  }

  Future<void> _scanCable() async {
    final List<Printer> printers = await Printing.listPrinters();
    _devices = printers
        .map(
          (Printer p) => DiscoveredPrinter(
            id: p.url,
            name: p.name,
            type: PrinterConnectionType.cable,
            detail: <String>[
              if (p.model != null && p.model!.trim().isNotEmpty) p.model!,
              if (p.isDefault) 'Default',
              if (!p.isAvailable) 'Unavailable',
            ].join(' · '),
            isDefault: p.isDefault,
            isAvailable: p.isAvailable,
          ),
        )
        .toList()
      ..sort((DiscoveredPrinter a, DiscoveredPrinter b) {
        if (a.isDefault != b.isDefault) return a.isDefault ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    _statusMessage = _devices.isEmpty
        ? 'No cable printers found. Install the USB printer driver in Windows first.'
        : 'Found ${_devices.length} system printer(s)';
  }

  Future<void> selectDevice(DiscoveredPrinter device) async {
    _connecting = true;
    _lastError = null;
    _statusMessage = 'Selecting ${device.name}…';
    notifyListeners();
    try {
      if (device.type == PrinterConnectionType.bluetooth) {
        await _selectBluetooth(device);
      } else {
        await _selectCable(device);
      }
    } catch (error) {
      _connected = false;
      _lastError = 'Select failed: $error';
      _statusMessage = _lastError;
    } finally {
      _connecting = false;
      notifyListeners();
    }
  }

  Future<void> _selectBluetooth(DiscoveredPrinter device) async {
    final bool ready = await ensureBluetoothReady();
    if (!ready && defaultTargetPlatform == TargetPlatform.android) {
      return;
    }
    try {
      await PrintBluetoothThermal.disconnect;
    } catch (_) {}

    final bool ok = await PrintBluetoothThermal.connect(
      macPrinterAddress: device.id,
    );
    if (!ok) {
      _connected = false;
      _lastError = 'Could not connect to ${device.name}';
      _statusMessage = _lastError;
      return;
    }
    _connected = true;
    _config = _config.copyWith(
      connectionType: PrinterConnectionType.bluetooth,
      address: device.id,
      name: device.name,
    );
    await _persist();
    _statusMessage = 'Connected · ${device.name}';
  }

  Future<void> _selectCable(DiscoveredPrinter device) async {
    _config = _config.copyWith(
      connectionType: PrinterConnectionType.cable,
      address: device.id,
      name: device.name,
    );
    await _persist();
    _connected = true;
    _statusMessage = 'Selected cable printer · ${device.name}';
  }

  Future<void> clearPrinter() async {
    try {
      if (_config.isBluetooth) {
        await PrintBluetoothThermal.disconnect;
      }
    } catch (_) {}
    _connected = false;
    _config = _config.copyWith(address: '', name: '');
    await _persist();
    _statusMessage = 'No thermal printer selected';
    _lastError = null;
    notifyListeners();
  }

  Future<bool> ensureConnected() async {
    if (!_config.isConfigured) {
      _lastError = 'Select a thermal printer in Settings first';
      _statusMessage = _lastError;
      notifyListeners();
      return false;
    }
    if (_config.isCable) {
      _connected = true;
      notifyListeners();
      return true;
    }
    try {
      final bool already = await PrintBluetoothThermal.connectionStatus;
      if (already) {
        _connected = true;
        notifyListeners();
        return true;
      }
      _connecting = true;
      _statusMessage = 'Connecting to ${_config.displayName}…';
      notifyListeners();
      final bool ok = await PrintBluetoothThermal.connect(
        macPrinterAddress: _config.address,
      );
      _connected = ok;
      if (!ok) {
        _lastError = 'Printer not reachable: ${_config.displayName}';
        _statusMessage = _lastError;
      } else {
        _statusMessage = 'Connected · ${_config.displayName}';
        _lastError = null;
      }
      return ok;
    } catch (error) {
      _connected = false;
      _lastError = 'Connect failed: $error';
      _statusMessage = _lastError;
      return false;
    } finally {
      _connecting = false;
      notifyListeners();
    }
  }

  Printer? _cablePrinter() {
    if (!_config.isCable || !_config.isConfigured) return null;
    return Printer(
      url: _config.address,
      name: _config.name.isEmpty ? _config.address : _config.name,
    );
  }

  /// Prints slips in small confirmed chunks. [onProgress] reports how many
  /// have actually left for the printer; on failure that count is where a
  /// Resume must start (never from 0, or tickets print twice).
  Future<bool> printSlips(
    List<ThermalSlip> slips, {
    void Function(int printed, int total)? onProgress,
  }) {
    // One batch at a time: a second order waits instead of its tickets
    // interleaving with a batch still on the printer.
    final Completer<bool> done = Completer<bool>();
    _printTail = _printTail.then((_) async {
      done.complete(await _printSlipsNow(slips, onProgress: onProgress));
    });
    return done.future;
  }

  Future<void> _printTail = Future<void>.value();

  Future<bool> _printSlipsNow(
    List<ThermalSlip> slips, {
    void Function(int printed, int total)? onProgress,
  }) async {
    if (slips.isEmpty) return true;
    if (_config.isPreviewMode) {
      onProgress?.call(slips.length, slips.length);
      return true;
    }
    if (!_config.isConfigured) {
      _lastError = 'No printer selected';
      notifyListeners();
      return false;
    }

    _printing = true;
    _lastError = null;
    notifyListeners();

    try {
      if (_config.isBluetooth) {
        return await _printBluetooth(slips, onProgress: onProgress);
      }
      return await _printCable(slips, onProgress: onProgress);
    } catch (error) {
      _lastError = 'Print error: $error';
      _statusMessage = _lastError;
      return false;
    } finally {
      _printing = false;
      notifyListeners();
    }
  }

  /// Slips per Bluetooth write. A dropped link (printer power cut) stops the
  /// batch here instead of losing the rest silently.
  static const int _bluetoothChunk = 10;

  /// Slips per Windows print job. A whole batch in one job made Windows
  /// restart it from ticket 1 after a paper-out / power cut (1000 became
  /// 1500+). Now at most this many can repeat on Resume.
  static const int _cableChunk = 5;

  /// Spooler prefix of our jobs, so stale failed ones can be removed.
  static const String _jobPrefix = 'parkpass_';

  static const Duration _pollEvery = Duration(milliseconds: 250);

  /// A job that neither finishes nor reports an error in this time is
  /// treated as stuck (printer silently off).
  static const Duration _jobTimeout = Duration(seconds: 45);

  bool _failBatch(
    String reason,
    int printed,
    int total,
    void Function(int printed, int total)? onProgress,
  ) {
    _lastError = printed > 0
        ? '$reason — printed $printed of $total. '
            'Fix the printer, then press Resume.'
        : '$reason — nothing printed. Fix the printer, then press Resume.';
    _statusMessage = _lastError;
    onProgress?.call(printed, total);
    return false;
  }

  Future<bool> _printBluetooth(
    List<ThermalSlip> slips, {
    void Function(int printed, int total)? onProgress,
  }) async {
    final bool linked = await ensureConnected();
    if (!linked) return false;

    int done = 0;
    while (done < slips.length) {
      final int end = math.min(done + _bluetoothChunk, slips.length);
      final List<int> bytes = await ThermalReceiptBuilder.buildBatch(
        slips: slips.sublist(done, end),
        config: _config,
      );
      final bool ok = await PrintBluetoothThermal.writeBytes(bytes);
      if (!ok || !await PrintBluetoothThermal.connectionStatus) {
        return _failBatch(
          'Printer disconnected',
          done,
          slips.length,
          onProgress,
        );
      }
      done = end;
      onProgress?.call(done, slips.length);
    }
    _statusMessage =
        'Printed ${slips.length} receipt${slips.length == 1 ? '' : 's'}';
    return true;
  }

  Future<bool> _printCable(
    List<ThermalSlip> slips, {
    void Function(int printed, int total)? onProgress,
  }) async {
    final Printer? target = _cablePrinter();
    if (target == null) {
      _lastError = 'No cable printer selected';
      _statusMessage = _lastError;
      return false;
    }
    final String spoolName = target.url;
    final PdfPageFormat format = CableReceiptPdf.formatFor(_config.paperWidthMm);
    final String batchId = DateTime.now().millisecondsSinceEpoch.toString();

    // A failed job left in the queue would print again by itself when the
    // printer comes back — remove ours before starting.
    // Only errored ones: a healthy job may belong to a batch still printing.
    _deleteOurJobs(spoolName, (SpoolJob j) => j.hasError);

    int done = 0;
    while (done < slips.length) {
      final String? before = WindowsPrintQueue.read(spoolName)?.printerProblem;
      if (before != null) {
        return _failBatch(before, done, slips.length, onProgress);
      }

      final int end = math.min(done + _cableChunk, slips.length);
      final Uint8List pdfBytes = await CableReceiptPdf.buildBatch(
        slips: slips.sublist(done, end),
        config: _config,
      );
      final String docName = '$_jobPrefix${batchId}_$done';
      final bool ok = await Printing.directPrintPdf(
        printer: target,
        name: docName,
        format: format,
        // Use our 58/80 mm page size — Windows paper defaults often scale wrong.
        usePrinterSettings: false,
        dynamicLayout: false,
        onLayout: (PdfPageFormat f) async => pdfBytes,
      );
      if (!ok) {
        return _failBatch('Print failed', done, slips.length, onProgress);
      }

      final String? problem = await _waitForJob(spoolName, docName);
      if (problem != null) {
        _deleteOurJobs(spoolName, (SpoolJob j) => j.document == docName);
        return _failBatch(problem, done, slips.length, onProgress);
      }
      done = end;
      onProgress?.call(done, slips.length);
    }
    _statusMessage =
        'Printed ${slips.length} receipt${slips.length == 1 ? '' : 's'}';
    return true;
  }

  /// Waits until [docName] has left the spooler. Returns an error message
  /// when the printer / job reports a problem or the job is stuck.
  Future<String?> _waitForJob(String spoolName, String docName) async {
    if (!WindowsPrintQueue.supported) return null;
    final DateTime deadline = DateTime.now().add(_jobTimeout);
    while (true) {
      final SpoolSnapshot? snap = WindowsPrintQueue.read(spoolName);
      // Cannot read the queue (renamed printer?) — fall back to fire-and-go.
      if (snap == null) return null;
      final SpoolJob? job = snap.jobs
          .where((SpoolJob j) => j.document == docName)
          .firstOrNull;
      if (job == null || job.isFinished) return null;
      if (job.hasError) return WindowsPrintQueue.describeJobStatus(job.status);
      final String? printerProblem = snap.printerProblem;
      if (printerProblem != null) return printerProblem;
      if (DateTime.now().isAfter(deadline)) {
        return 'Printer not responding';
      }
      await Future<void>.delayed(_pollEvery);
    }
  }

  void _deleteOurJobs(String spoolName, bool Function(SpoolJob) which) {
    final SpoolSnapshot? snap = WindowsPrintQueue.read(spoolName);
    if (snap == null) return;
    for (final SpoolJob job in snap.jobs) {
      if (job.document.startsWith(_jobPrefix) &&
          !job.isFinished &&
          which(job)) {
        WindowsPrintQueue.deleteJob(spoolName, job.id);
      }
    }
  }
}

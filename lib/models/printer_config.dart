/// Receipt behaviour: show only, or send to a real printer.
enum PrinterOutputMode {
  preview,
  printer,
}

extension PrinterOutputModeX on PrinterOutputMode {
  String get label => switch (this) {
        PrinterOutputMode.preview => 'Preview',
        PrinterOutputMode.printer => 'Printer',
      };

  static PrinterOutputMode fromName(String? raw) {
    return PrinterOutputMode.values.firstWhere(
      (PrinterOutputMode t) => t.name == raw,
      orElse: () => PrinterOutputMode.preview,
    );
  }
}

/// How the thermal printer is connected to this device.
enum PrinterConnectionType {
  bluetooth,
  cable,
}

extension PrinterConnectionTypeX on PrinterConnectionType {
  String get label => switch (this) {
        PrinterConnectionType.bluetooth => 'Bluetooth',
        PrinterConnectionType.cable => 'Cable / USB',
      };

  static PrinterConnectionType fromName(String? raw) {
    return PrinterConnectionType.values.firstWhere(
      (PrinterConnectionType t) => t.name == raw,
      orElse: () => PrinterConnectionType.bluetooth,
    );
  }
}

/// A discovered printer shown in Settings (Bluetooth or system cable).
class DiscoveredPrinter {
  const DiscoveredPrinter({
    required this.id,
    required this.name,
    required this.type,
    this.detail = '',
    this.isDefault = false,
    this.isAvailable = true,
  });

  /// MAC for Bluetooth, system URL for cable.
  final String id;
  final String name;
  final PrinterConnectionType type;
  final String detail;
  final bool isDefault;
  final bool isAvailable;
}

/// Local thermal printer preferences persisted on this device.
class PrinterConfig {
  const PrinterConfig({
    this.outputMode = PrinterOutputMode.preview,
    this.connectionType = PrinterConnectionType.bluetooth,
    this.address = '',
    this.name = '',
    this.autoCut = true,
    this.printLogo = false,
    this.paperWidthMm = 58,
    this.showPrintPopup = true,
  });

  /// Preview = show receipts only. Printer = send to hardware.
  final PrinterOutputMode outputMode;
  final PrinterConnectionType connectionType;

  /// Bluetooth MAC or cable printer system URL.
  final String address;
  final String name;
  final bool autoCut;
  final bool printLogo;

  /// 58 or 80 mm roll.
  final int paperWidthMm;

  /// When true, Ticket Booking / Food POS open the print dialog after save.
  final bool showPrintPopup;

  bool get isPreviewMode => outputMode == PrinterOutputMode.preview;
  bool get isPrinterMode => outputMode == PrinterOutputMode.printer;
  bool get isConfigured => address.trim().isNotEmpty;

  bool get isBluetooth => connectionType == PrinterConnectionType.bluetooth;
  bool get isCable => connectionType == PrinterConnectionType.cable;

  String get displayName {
    if (isPreviewMode) return 'Preview mode';
    final String n = name.trim();
    if (n.isNotEmpty) return n;
    if (isConfigured) return address;
    return 'No printer';
  }

  PrinterConfig copyWith({
    PrinterOutputMode? outputMode,
    PrinterConnectionType? connectionType,
    String? address,
    String? name,
    bool? autoCut,
    bool? printLogo,
    int? paperWidthMm,
    bool? showPrintPopup,
  }) {
    return PrinterConfig(
      outputMode: outputMode ?? this.outputMode,
      connectionType: connectionType ?? this.connectionType,
      address: address ?? this.address,
      name: name ?? this.name,
      autoCut: autoCut ?? this.autoCut,
      printLogo: printLogo ?? this.printLogo,
      paperWidthMm: paperWidthMm ?? this.paperWidthMm,
      showPrintPopup: showPrintPopup ?? this.showPrintPopup,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'outputMode': outputMode.name,
        'connectionType': connectionType.name,
        'address': address,
        // Keep legacy key so older installs still load.
        'macAddress': address,
        'name': name,
        'autoCut': autoCut,
        'printLogo': printLogo,
        'paperWidthMm': paperWidthMm,
        'showPrintPopup': showPrintPopup,
      };

  factory PrinterConfig.fromJson(Map<String, dynamic> json) {
    final int width = (json['paperWidthMm'] as num?)?.toInt() ?? 58;
    final String address = (json['address'] ?? json['macAddress'] ?? '')
        .toString();
    // Legacy installs had no outputMode but often had a printer selected.
    final PrinterOutputMode mode = json['outputMode'] == null &&
            address.trim().isNotEmpty
        ? PrinterOutputMode.printer
        : PrinterOutputModeX.fromName(json['outputMode']?.toString());
    return PrinterConfig(
      outputMode: mode,
      connectionType: PrinterConnectionTypeX.fromName(
        json['connectionType']?.toString(),
      ),
      address: address,
      name: (json['name'] ?? '').toString(),
      autoCut: json['autoCut'] as bool? ?? true,
      printLogo: json['printLogo'] as bool? ?? false,
      paperWidthMm: width == 80 ? 80 : 58,
      showPrintPopup: json['showPrintPopup'] as bool? ?? true,
    );
  }
}

/// One thermal slip ready to print (matches on-screen CompactPosReceipt).
class ThermalSlip {
  const ThermalSlip({
    required this.storeName,
    required this.total,
    this.address = '',
    this.createdAt,
    this.tokenNo,
    this.lines = const <ThermalSlipLine>[],
  });

  final String storeName;
  final String address;
  final DateTime? createdAt;
  final int? tokenNo;
  final List<ThermalSlipLine> lines;
  final double total;
}

class ThermalSlipLine {
  const ThermalSlipLine({
    required this.title,
    required this.unitPrice,
    required this.quantity,
  });

  final String title;
  final double unitPrice;
  final int quantity;

  double get lineTotal => unitPrice * quantity;

  String get detail {
    final bool whole = (unitPrice - unitPrice.roundToDouble()).abs() < 0.005;
    final String price =
        whole ? unitPrice.round().toString() : unitPrice.toStringAsFixed(2);
    return '$price x $quantity';
  }
}

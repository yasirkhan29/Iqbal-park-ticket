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
    this.ticketTitle = defaultTicketTitle,
    this.leftMarginMm = defaultLeftMarginMm,
  });

  static const String defaultTicketTitle = 'Iqbal Park Ticket';
  static const int defaultLeftMarginMm = 4;
  static const int maxLeftMarginMm = 10;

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

  /// Header printed on every ticket / receipt slip.
  final String ticketTitle;

  /// Extra left margin for cable (PDF) printing. Some drivers (e.g. Epson)
  /// start printing left of the paper edge and clip the first letters.
  final int leftMarginMm;

  String get receiptTitle {
    final String t = ticketTitle.trim();
    return t.isEmpty ? defaultTicketTitle : t;
  }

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
    String? ticketTitle,
    int? leftMarginMm,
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
      ticketTitle: ticketTitle ?? this.ticketTitle,
      leftMarginMm: leftMarginMm ?? this.leftMarginMm,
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
        'ticketTitle': ticketTitle,
        'leftMarginMm': leftMarginMm,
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
      ticketTitle: () {
        final String raw = (json['ticketTitle'] ?? '').toString().trim();
        return raw.isEmpty ? defaultTicketTitle : raw;
      }(),
      leftMarginMm: ((json['leftMarginMm'] as num?)?.toInt() ??
              defaultLeftMarginMm)
          .clamp(0, maxLeftMarginMm),
    );
  }
}

/// One thermal slip ready to print (matches on-screen CompactPosReceipt).
/// A print batch that did not finish (printer error, app closed, power cut).
class PendingPrintBatch {
  const PendingPrintBatch({
    required this.label,
    required this.slips,
    required this.printed,
    required this.startedAt,
    this.reason,
  });

  /// e.g. order id, shown in the recovery popup.
  final String label;
  final List<ThermalSlip> slips;

  /// Best estimate of slips already on paper (operator confirms).
  final int printed;
  final DateTime startedAt;

  /// Last printer error, or null when the app itself was closed.
  final String? reason;

  int get total => slips.length;
}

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

  /// Persisted with an unfinished print batch (resume after power cut).
  Map<String, dynamic> toJson() => <String, dynamic>{
        'storeName': storeName,
        'address': address,
        if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
        if (tokenNo != null) 'tokenNo': tokenNo,
        'total': total,
        'lines': lines.map((ThermalSlipLine l) => l.toJson()).toList(),
      };

  factory ThermalSlip.fromJson(Map<String, dynamic> json) {
    return ThermalSlip(
      storeName: (json['storeName'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()),
      tokenNo: (json['tokenNo'] as num?)?.toInt(),
      total: (json['total'] as num?)?.toDouble() ?? 0,
      lines: ((json['lines'] as List<dynamic>?) ?? const <dynamic>[])
          .whereType<Map>()
          .map(
            (Map l) => ThermalSlipLine.fromJson(Map<String, dynamic>.from(l)),
          )
          .toList(),
    );
  }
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

  Map<String, dynamic> toJson() => <String, dynamic>{
        'title': title,
        'unitPrice': unitPrice,
        'quantity': quantity,
      };

  factory ThermalSlipLine.fromJson(Map<String, dynamic> json) {
    return ThermalSlipLine(
      title: (json['title'] ?? '').toString(),
      unitPrice: (json['unitPrice'] as num?)?.toDouble() ?? 0,
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
    );
  }

  double get lineTotal => unitPrice * quantity;

  String get detail {
    final bool whole = (unitPrice - unitPrice.roundToDouble()).abs() < 0.005;
    final String price =
        whole ? unitPrice.round().toString() : unitPrice.toStringAsFixed(2);
    return '$price x $quantity';
  }
}

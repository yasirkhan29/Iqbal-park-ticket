import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/config/api_config.dart';
import '../../core/config/lan_constants.dart';
import '../../core/services/lan_connectivity_service.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/discovered_server.dart';
import '../../models/lan_role.dart';
import '../../models/printer_config.dart';
import '../../models/store_settings.dart';
import '../../providers/app_controller.dart';
import '../../providers/lan_network_provider.dart';
import '../../providers/printer_provider.dart';
import '../../providers/store_settings_provider.dart';
import '../../providers/user_directory_provider.dart';
import '../reports/report_layout.dart';

/// Settings screen. Read-only for server-driven values; local toggles stay editable.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.controller,
    this.standalone = false,
  });
  final AppController controller;

  /// Opened from the login screen (own scaffold + back).
  final bool standalone;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _lanHostController = TextEditingController();
  final TextEditingController _posBaseUrlController = TextEditingController();
  final TextEditingController _ticketTitleController = TextEditingController();
  bool _savingPosUrl = false;
  bool _savingTicketTitle = false;
  bool _ticketTitleSeeded = false;

  @override
  void initState() {
    super.initState();
    _posBaseUrlController.text = ApiConfig.posBaseUrl;
  }

  @override
  void dispose() {
    _lanHostController.dispose();
    _posBaseUrlController.dispose();
    _ticketTitleController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ticketTitleSeeded) return;
    _ticketTitleController.text =
        context.read<PrinterProvider>().config.ticketTitle;
    _ticketTitleSeeded = true;
  }

  Future<void> _saveTicketTitle() async {
    setState(() => _savingTicketTitle = true);
    try {
      await context
          .read<PrinterProvider>()
          .setTicketTitle(_ticketTitleController.text);
      if (!mounted) return;
      _ticketTitleController.text =
          context.read<PrinterProvider>().config.receiptTitle;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Ticket title saved: ${_ticketTitleController.text}',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _savingTicketTitle = false);
    }
  }

  Future<void> _savePosBaseUrl() async {
    final String raw = _posBaseUrlController.text.trim();
    if (raw.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a POS Base URL first.')),
      );
      return;
    }
    setState(() => _savingPosUrl = true);
    try {
      await ApiConfig.setPosBaseUrl(raw);
      _posBaseUrlController.text = ApiConfig.posBaseUrl;
      if (!mounted) return;
      await context.read<LanConnectivityService>().checkNow();
      if (!mounted) return;
      await context.read<UserDirectoryProvider>().load(force: true);
      if (!mounted) return;
      await context.read<StoreSettingsProvider>().load(force: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('POS Base URL saved: ${ApiConfig.posBaseUrl}')),
      );
      setState(() {});
    } finally {
      if (mounted) setState(() => _savingPosUrl = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final StoreSettingsProvider settingsProvider =
        context.watch<StoreSettingsProvider>();
    final LanNetworkProvider lan = context.watch<LanNetworkProvider>();
    final PrinterProvider printer = context.watch<PrinterProvider>();
    final StoreSettings ts = settingsProvider.settingsOrFallback;
    final String paperLabel =
        printer.config.paperWidthMm == 58 ? '58 mm' : '80 mm';

    final Widget body = ReportPageBody(
      children: <Widget>[
        const ReportPageHeader(
          title: 'Settings',
          subtitle:
              'POS Base URL, offline LAN (direct cable IP), printer options, and ticket format.',
          icon: Icons.settings_outlined,
        ),
        _posBaseUrlCard(),
        const SizedBox(height: 14),
        _lanRoleCard(lan),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints c) {
            final bool stacked = c.maxWidth < 900;
            final Widget printerCard = ReportCard(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const ReportSectionTitle(
                    title: 'Thermal Printer',
                    subtitle:
                        'Preview mode only shows receipts. Printer mode sends '
                        'them to Bluetooth or Cable/USB at high speed.',
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<PrinterOutputMode>(
                    segments: const <ButtonSegment<PrinterOutputMode>>[
                      ButtonSegment<PrinterOutputMode>(
                        value: PrinterOutputMode.preview,
                        label: Text('Preview'),
                        icon: Icon(Icons.visibility_outlined),
                      ),
                      ButtonSegment<PrinterOutputMode>(
                        value: PrinterOutputMode.printer,
                        label: Text('Printer'),
                        icon: Icon(Icons.print_outlined),
                      ),
                    ],
                    selected: <PrinterOutputMode>{printer.config.outputMode},
                    onSelectionChanged: (Set<PrinterOutputMode> next) {
                      if (next.isEmpty) return;
                      printer.setOutputMode(next.first);
                    },
                  ),
                  const SizedBox(height: 10),
                  _selectedPrinterBanner(printer),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: printer.config.showPrintPopup,
                    onChanged: (bool v) => printer.setShowPrintPopup(v),
                    title: const Text('Print popup'),
                    subtitle: const Text(
                      'After Ticket Booking / Food POS save, show the '
                      'print preview dialog',
                    ),
                  ),
                  if (printer.isPrinterMode) ...<Widget>[
                    const SizedBox(height: 10),
                    SegmentedButton<PrinterConnectionType>(
                      segments: const <ButtonSegment<PrinterConnectionType>>[
                        ButtonSegment<PrinterConnectionType>(
                          value: PrinterConnectionType.bluetooth,
                          label: Text('Bluetooth'),
                          icon: Icon(Icons.bluetooth),
                        ),
                        ButtonSegment<PrinterConnectionType>(
                          value: PrinterConnectionType.cable,
                          label: Text('Cable / USB'),
                          icon: Icon(Icons.usb),
                        ),
                      ],
                      selected: <PrinterConnectionType>{
                        printer.config.connectionType,
                      },
                      onSelectionChanged: (Set<PrinterConnectionType> next) {
                        if (next.isEmpty) return;
                        printer.setConnectionType(next.first);
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: printer.scanning || printer.connecting
                                ? null
                                : () => printer.refreshDevices(),
                            icon: printer.scanning
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Icon(
                                    printer.config.isBluetooth
                                        ? Icons.bluetooth_searching
                                        : Icons.print_outlined,
                                  ),
                            label: Text(
                              printer.scanning
                                  ? 'Scanning…'
                                  : printer.config.isBluetooth
                                      ? 'Scan Bluetooth printers'
                                      : 'Scan cable printers',
                            ),
                          ),
                        ),
                        if (printer.hasPrinter) ...<Widget>[
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: printer.connecting || printer.printing
                                ? null
                                : () => printer.clearPrinter(),
                            child: const Text('Clear'),
                          ),
                        ],
                      ],
                    ),
                    if (printer.statusMessage != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        printer.statusMessage!,
                        style: TextStyle(
                          fontSize: 12,
                          color: printer.lastError != null
                              ? const Color(0xFFEF4444)
                              : AppUi.muted(context),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    if (printer.devices.isEmpty)
                      Text(
                        printer.config.isBluetooth
                            ? 'Pair the thermal printer in Windows/Android Bluetooth '
                                'settings first, then scan here and tap Select.'
                            : 'Install the USB/cable printer driver so it appears in '
                                'Windows Printers, then scan here and tap Select.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppUi.muted(context),
                        ),
                      )
                    else
                      ...printer.devices.map(
                        (DiscoveredPrinter device) =>
                            _printerDeviceTile(printer, device),
                      ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: printer.config.autoCut,
                      onChanged: (bool v) => printer.setAutoCut(v),
                      title: const Text('Auto Cut'),
                      subtitle: const Text('Cut paper after each receipt'),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: printer.config.printLogo,
                      onChanged: (bool v) => printer.setPrintLogo(v),
                      title: const Text('Print Logo'),
                      subtitle: const Text('Reserved for logo on tickets'),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: paperLabel,
                      decoration: InputDecoration(
                        labelText: 'Paper Width',
                        helperText: 'Must match the paper roll in the printer',
                        filled: true,
                        fillColor: AppUi.fillStrong(context),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      items: const <String>['58 mm', '80 mm']
                          .map(
                            (String s) => DropdownMenuItem<String>(
                              value: s,
                              child: Text(s),
                            ),
                          )
                          .toList(),
                      onChanged: (String? v) {
                        if (v == null) return;
                        printer.setPaperWidthMm(v.startsWith('58') ? 58 : 80);
                      },
                    ),
                    if (printer.config.isCable) ...<Widget>[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int>(
                        value: printer.config.leftMarginMm,
                        decoration: InputDecoration(
                          labelText: 'Left Margin',
                          helperText:
                              'Increase if letters are cut on the left side',
                          filled: true,
                          fillColor: AppUi.fillStrong(context),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        items: List<int>.generate(
                          PrinterConfig.maxLeftMarginMm + 1,
                          (int mm) => mm,
                        )
                            .map(
                              (int mm) => DropdownMenuItem<int>(
                                value: mm,
                                child: Text('$mm mm'),
                              ),
                            )
                            .toList(),
                        onChanged: (int? v) {
                          if (v == null) return;
                          printer.setLeftMarginMm(v);
                        },
                      ),
                    ],
                  ] else ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      'Preview mode: Food POS & Ticket Booking show receipts on '
                      'screen only — nothing is sent to a printer.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppUi.muted(context),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: widget.controller.isDarkMode,
                    onChanged: (bool v) => widget.controller.setThemeMode(
                      v ? ThemeMode.dark : ThemeMode.light,
                    ),
                    title: const Text('Dark Mode'),
                    subtitle: const Text('Use dark theme across the app'),
                  ),
                ],
              ),
            );

            final Widget ticket = ReportCard(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const ReportSectionTitle(
                    title: 'Ticket Format',
                    subtitle:
                        'Printed slip title is local. Store name below comes from the server.',
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _ticketTitleController,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      labelText: 'Ticket title',
                      hintText: PrinterConfig.defaultTicketTitle,
                      helperText: 'Shown on every printed ticket / receipt',
                      filled: true,
                      fillColor: AppUi.fillStrong(context),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onSubmitted: (_) => _saveTicketTitle(),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      onPressed:
                          _savingTicketTitle ? null : _saveTicketTitle,
                      child: _savingTicketTitle
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Text('Save title'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (settingsProvider.isLoading)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: LinearProgressIndicator(),
                    ),
                  if (settingsProvider.error != null) ...<Widget>[
                    Text(
                      'Live settings unavailable. Showing fallback data.',
                      style: TextStyle(
                        fontSize: 12,
                        color: alpha(const Color(0xFFFFB155), 0.95),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (ts.hasLogo)
                    Center(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.network(
                          ts.logoUrl,
                          width: 84,
                          height: 84,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _logoFallback(),
                        ),
                      ),
                    )
                  else
                    Center(child: _logoFallback()),
                  const SizedBox(height: 12),
                  _kv('Store Name', ts.storeName),
                  _kv('Address', ts.address),
                  _kv('Phone', ts.phone),
                  _kv('Email', ts.email),
                  _kv(
                    'Logo URL',
                    ts.logoUrl.isEmpty ? 'Not available' : ts.logoUrl,
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: settingsProvider.isLoading
                          ? null
                          : () => context.read<StoreSettingsProvider>().load(
                                force: true,
                              ),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Refresh'),
                    ),
                  ),
                ],
              ),
            );

            if (stacked) {
              return Column(
                children: <Widget>[
                  printerCard,
                  const SizedBox(height: 14),
                  ticket,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(child: printerCard),
                const SizedBox(width: 14),
                Expanded(child: ticket),
              ],
            );
          },
        ),
      ],
    );

    if (!widget.standalone) return body;

    return ParkBackground(
      showImage: false,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Settings'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: body,
          ),
        ),
      ),
    );
  }

  Widget _selectedPrinterBanner(PrinterProvider printer) {
    final bool preview = printer.isPreviewMode;
    final bool ok = !preview && printer.hasPrinter;
    final Color color = preview
        ? const Color(0xFF38BDF8)
        : ok
            ? const Color(0xFF45D483)
            : const Color(0xFFFFB155);
    final IconData icon = preview
        ? Icons.visibility_outlined
        : !ok
            ? Icons.print_disabled_outlined
            : printer.config.isBluetooth
                ? Icons.bluetooth_connected
                : Icons.usb;
    final String title = preview
        ? 'Preview mode'
        : ok
            ? '${printer.config.connectionType.label}: ${printer.printerLabel}'
            : 'No printer selected';
    final String subtitle = preview
        ? 'Receipts display on screen — printing is off'
        : ok
            ? '${printer.config.address}${printer.connected ? ' · ready' : ''}'
            : 'Select Bluetooth or Cable / USB printer below';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: alpha(color, 0.14),
        border: Border.all(color: alpha(color, 0.45)),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11,
                    color: AppUi.muted(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _printerDeviceTile(
    PrinterProvider printer,
    DiscoveredPrinter device,
  ) {
    final bool selected =
        printer.config.address.toLowerCase() == device.id.toLowerCase() &&
            printer.config.connectionType == device.type;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: selected
            ? alpha(const Color(0xFF45D483), 0.14)
            : AppUi.fill(context),
        border: Border.all(
          color: selected
              ? alpha(const Color(0xFF45D483), 0.4)
              : AppUi.border(context),
        ),
      ),
      child: ListTile(
        leading: Icon(
          selected
              ? Icons.print
              : device.type == PrinterConnectionType.bluetooth
                  ? Icons.bluetooth
                  : Icons.usb,
          color: selected ? const Color(0xFF45D483) : null,
        ),
        title: Text(
          device.name,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          device.detail.isEmpty ? device.id : device.detail,
        ),
        trailing: FilledButton(
          onPressed: printer.connecting || !device.isAvailable
              ? null
              : () => printer.selectDevice(device),
          child: Text(
            selected && printer.connected
                ? 'Selected'
                : selected
                    ? 'Reconnect'
                    : 'Select',
          ),
        ),
      ),
    );
  }

  Widget _posBaseUrlCard() {
    return ReportCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const ReportSectionTitle(
            title: 'POS Base URL',
            subtitle:
                'Add once. Users, food menu, settings and cloud save all use this host.',
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _posBaseUrlController,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: 'Base URL',
                    hintText: ApiConfig.examplePosBaseUrl,
                    filled: true,
                    fillColor: AppUi.fillStrong(context),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onSubmitted: (_) => _savePosBaseUrl(),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 56,
                child: FilledButton(
                  onPressed: _savingPosUrl ? null : _savePosBaseUrl,
                  child: _savingPosUrl
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save'),
                ),
              ),
            ],
          ),
          if (ApiConfig.hasPosBaseUrl) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              'Active: ${ApiConfig.posBaseUrl}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppUi.muted(context),
              ),
            ),
          ] else ...<Widget>[
            const SizedBox(height: 8),
            const Text(
              'No base URL yet. Save one before login.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFFD97706),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _lanRoleCard(LanNetworkProvider lan) {
    return ReportCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const ReportSectionTitle(
            title: 'LAN Role — Client / Server',
            subtitle:
                'Works fully offline on a direct Ethernet cable (no router, no internet). '
                'Set one PC as Server and type its IP on the client — e.g. 192.168.0.100. '
                'After connect, any staff user already cached on the server can sign in. '
                'Scan is extra; Windows Firewall must allow TCP 8787 and UDP 8788.',
          ),
          const SizedBox(height: 12),
          SegmentedButton<LanRole>(
            segments: const <ButtonSegment<LanRole>>[
              ButtonSegment<LanRole>(
                value: LanRole.server,
                label: Text('Server'),
                icon: Icon(Icons.dns_outlined),
              ),
              ButtonSegment<LanRole>(
                value: LanRole.client,
                label: Text('Client'),
                icon: Icon(Icons.devices_outlined),
              ),
            ],
            selected: <LanRole>{lan.role},
            onSelectionChanged: (Set<LanRole> next) {
              if (next.isEmpty) return;
              lan.setRole(next.first);
            },
          ),
          const SizedBox(height: 14),
          _statusBanner(lan),
          const SizedBox(height: 14),
          if (lan.isServer) _serverPanel(lan) else _clientPanel(lan),
        ],
      ),
    );
  }

  Widget _statusBanner(LanNetworkProvider lan) {
    final Color color = switch (lan.status) {
      LanConnectionStatus.connected || LanConnectionStatus.hosting =>
        const Color(0xFF45D483),
      LanConnectionStatus.failed => const Color(0xFFEF4444),
      LanConnectionStatus.reconnecting => const Color(0xFFF59E0B),
      LanConnectionStatus.scanning || LanConnectionStatus.connecting =>
        const Color(0xFF38BDF8),
      LanConnectionStatus.idle => const Color(0xFFFFB155),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: alpha(color, 0.14),
        border: Border.all(color: alpha(color, 0.45)),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.circle, size: 10, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              lan.statusMessage ?? lan.status.name,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppUi.ink(context),
              ),
            ),
          ),
          if (lan.isScanning ||
              lan.status == LanConnectionStatus.connecting ||
              lan.status == LanConnectionStatus.reconnecting)
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
        ],
      ),
    );
  }

  Widget _serverPanel(LanNetworkProvider lan) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'This PC is the park server. Client sales land here (reports). '
          'Plug internet into this PC only — it uploads to the online POS. '
          'After a power cut, keep this app running as Server; clients reconnect by themselves.',
          style: TextStyle(color: AppUi.muted(context), fontSize: 13),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: AppUi.fillStrong(context),
            border: Border.all(color: AppUi.border(context)),
          ),
          child: Row(
            children: <Widget>[
              Icon(Icons.computer_rounded, color: AppUi.ink(context)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      lan.localHostname,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Port ${LanConstants.httpPort}  ·  ${lan.serverShareHint}',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppUi.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: lan.primaryIpv4.isNotEmpty
                    ? 'Copy server IP'
                    : 'Copy computer name',
                onPressed: () async {
                  final String copy = lan.primaryIpv4.isNotEmpty
                      ? lan.primaryIpv4
                      : lan.localHostname;
                  await Clipboard.setData(ClipboardData(text: copy));
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Copied “$copy”'),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
                icon: const Icon(Icons.copy_rounded),
              ),
            ],
          ),
        ),
        if (lan.localIpv4Addresses.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            'LAN IP (give this to clients)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppUi.ink(context),
            ),
          ),
          const SizedBox(height: 6),
          ...lan.localIpv4Addresses.map(
            (String ip) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: AppUi.fill(context),
                  border: Border.all(color: AppUi.border(context)),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.lan_outlined, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        ip,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    Text(
                      'TCP ${LanConstants.httpPort}',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppUi.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          'Windows firewall must allow TCP ${LanConstants.httpPort} and UDP ${LanConstants.discoveryPort}. '
          'On a two-PC cable, Scan may find nothing — clients should type the IP above.',
          style: TextStyle(fontSize: 11, color: AppUi.muted(context)),
        ),
      ],
    );
  }

  Widget _clientPanel(LanNetworkProvider lan) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Connect once with the server IP (example 192.168.0.100). Pairing is saved — after a power cut this PC reconnects automatically. You do not need to scan again. Tickets stay on this PC and also copy to the server PC for reports.',
          style: TextStyle(color: AppUi.muted(context), fontSize: 13),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                controller: _lanHostController,
                keyboardType: TextInputType.text,
                decoration: InputDecoration(
                  labelText: 'Server IP or computer name',
                  hintText: '192.168.0.100',
                  filled: true,
                  fillColor: AppUi.fillStrong(context),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onSubmitted: (String value) => lan.connectByAddress(value),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: lan.status == LanConnectionStatus.connecting
                  ? null
                  : () => lan.connectByAddress(_lanHostController.text),
              child: const Text('Connect'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.tonalIcon(
            onPressed: lan.isScanning ? null : () => lan.scanForServers(),
            icon: const Icon(Icons.radar),
            label: Text(lan.isScanning ? 'Scanning…' : 'Scan LAN'),
          ),
        ),
        if (lan.pairedServer != null) ...<Widget>[
          const SizedBox(height: 12),
          _pairedTile(lan),
        ],
        const SizedBox(height: 12),
        if (lan.discovered.isEmpty)
          Text(
            'No servers listed yet. Start one PC as Server, then tap Scan LAN.',
            style: TextStyle(fontSize: 12, color: AppUi.muted(context)),
          )
        else
          ...lan.discovered.map((DiscoveredServer s) => _serverTile(lan, s)),
      ],
    );
  }

  Widget _pairedTile(LanNetworkProvider lan) {
    final DiscoveredServer s = lan.pairedServer!;
    final bool ok = lan.status == LanConnectionStatus.connected;
    final bool waiting = lan.status == LanConnectionStatus.reconnecting ||
        lan.status == LanConnectionStatus.connecting;
    final Color tone = ok
        ? const Color(0xFF45D483)
        : waiting
            ? const Color(0xFFF59E0B)
            : const Color(0xFFEF4444);
    final String title = ok
        ? 'Connected with ${s.hostname} — success'
        : waiting
            ? 'Waiting for ${s.hostname} — auto reconnect'
            : 'Connection to ${s.hostname} — failed';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: alpha(tone, 0.12),
        border: Border.all(color: alpha(tone, 0.4)),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            ok
                ? Icons.check_circle_outline
                : waiting
                    ? Icons.hourglass_top_outlined
                    : Icons.error_outline,
            color: tone,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  s.displayName,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppUi.muted(context),
                  ),
                ),
                if (s.replyFromIp != null && s.replyFromIp!.isNotEmpty)
                  Text(
                    'IP ${s.replyFromIp}:${s.httpPort}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppUi.ink(context),
                    ),
                  ),
                if (waiting)
                  Text(
                    'Pairing saved — waiting for the server PC. Do not scan again.',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppUi.muted(context),
                    ),
                  ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => lan.recheckConnection(),
            child: const Text('Recheck'),
          ),
          TextButton(
            onPressed: () => lan.disconnectClient(),
            child: const Text('Disconnect'),
          ),
        ],
      ),
    );
  }

  Widget _serverTile(LanNetworkProvider lan, DiscoveredServer server) {
    final bool selected =
        lan.pairedServer?.hostname.toLowerCase() == server.hostname.toLowerCase();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: selected
            ? alpha(const Color(0xFF45D483), 0.14)
            : AppUi.fill(context),
        border: Border.all(
          color: selected
              ? alpha(const Color(0xFF45D483), 0.4)
              : AppUi.border(context),
        ),
      ),
      child: ListTile(
        leading: const Icon(Icons.dns_outlined),
        title: Text(
          server.hostname,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          '${server.displayName} · port ${server.httpPort}'
          '${server.replyFromIp != null ? ' · seen via ${server.replyFromIp}' : ''}',
        ),
        trailing: FilledButton(
          onPressed: lan.status == LanConnectionStatus.connecting
              ? null
              : () => lan.connectTo(server),
          child: Text(selected && lan.isConnected ? 'Connected' : 'Connect'),
        ),
      ),
    );
  }

  Widget _logoFallback() {
    return Container(
      width: 84,
      height: 84,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: AppUi.fillStrong(context),
      ),
      child: const Icon(Icons.storefront_outlined, size: 34),
    );
  }

  Widget _kv(String k, String v) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: AppUi.fill(context),
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 100,
            child: Text(
              k,
              style: TextStyle(
                fontSize: 12,
                color: AppUi.muted(context),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

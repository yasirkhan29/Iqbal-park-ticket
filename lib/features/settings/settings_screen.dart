import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/config/api_config.dart';
import '../../core/config/lan_constants.dart';
import '../../core/services/lan_connectivity_service.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/discovered_server.dart';
import '../../models/lan_role.dart';
import '../../models/store_settings.dart';
import '../../providers/app_controller.dart';
import '../../providers/lan_network_provider.dart';
import '../../providers/store_settings_provider.dart';
import '../reports/report_layout.dart';

/// Settings screen. Read-only for server-driven values; local toggles stay editable.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _autoCut = true;
  bool _printLogo = true;
  String _paperSize = '80 mm';

  @override
  Widget build(BuildContext context) {
    final StoreSettingsProvider settingsProvider =
        context.watch<StoreSettingsProvider>();
    final LanNetworkProvider lan = context.watch<LanNetworkProvider>();
    final StoreSettings ts = settingsProvider.settingsOrFallback;

    return ReportPageBody(
      children: <Widget>[
        const ReportPageHeader(
          title: 'Settings',
          subtitle:
              'Client/Server LAN (computer name), printer options, and ticket format.',
          icon: Icons.settings_outlined,
        ),
        _lanRoleCard(lan),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints c) {
            final bool stacked = c.maxWidth < 900;
            final Widget printer = ReportCard(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const ReportSectionTitle(
                    title: 'Printer & App',
                    subtitle: 'Local preferences for this device',
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _autoCut,
                    onChanged: (bool v) => setState(() => _autoCut = v),
                    title: const Text('Auto Cut'),
                    subtitle: const Text('Cut paper after each print'),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _printLogo,
                    onChanged: (bool v) => setState(() => _printLogo = v),
                    title: const Text('Print Logo'),
                    subtitle: const Text('Include park logo on tickets'),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: widget.controller.isDarkMode,
                    onChanged: (bool v) => widget.controller.setThemeMode(
                      v ? ThemeMode.dark : ThemeMode.light,
                    ),
                    title: const Text('Dark Mode'),
                    subtitle: const Text('Use dark theme across the app'),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _paperSize,
                    decoration: InputDecoration(
                      labelText: 'Paper Width',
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
                      if (v != null) setState(() => _paperSize = v);
                    },
                  ),
                  const SizedBox(height: 16),
                  const ReportSectionTitle(
                    title: 'POS API (SoftPitch)',
                    subtitle: 'Cloud / hotel POS host for food & users',
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    initialValue: ApiConfig.posBaseUrl,
                    decoration: InputDecoration(
                      labelText: 'POS base URL',
                      hintText: 'https://poshotel.softpitch.net',
                      filled: true,
                      fillColor: AppUi.fillStrong(context),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onFieldSubmitted: (String value) async {
                      await ApiConfig.setPosBaseUrl(value);
                      if (!context.mounted) return;
                      await context.read<LanConnectivityService>().checkNow();
                      setState(() {});
                    },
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
                    subtitle: 'Read-only values from the server',
                  ),
                  const SizedBox(height: 12),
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
                  printer,
                  const SizedBox(height: 14),
                  ticket,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(child: printer),
                const SizedBox(width: 14),
                Expanded(child: ticket),
              ],
            );
          },
        ),
      ],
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
                'Communicate by computer name (not IP). IPs can change; hostnames stay stable. '
                'Contingency: set the counter with the Bluetooth printer as LAN Server so other '
                'PCs keep working when the main network/API is down.',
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
          if (lan.isScanning || lan.status == LanConnectionStatus.connecting)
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
          'This PC is the LAN server. Put this computer name on client machines:',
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
                tooltip: 'Copy computer name',
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: lan.localHostname));
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Copied “${lan.localHostname}”'),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
                icon: const Icon(Icons.copy_rounded),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Clients discover this name automatically on the LAN. Windows firewall must allow ports ${LanConstants.httpPort} (TCP) and ${LanConstants.discoveryPort} (UDP).',
          style: TextStyle(fontSize: 11, color: AppUi.muted(context)),
        ),
      ],
    );
  }

  Widget _clientPanel(LanNetworkProvider lan) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Scan the LAN for ParkPass servers (by computer name).',
                style: TextStyle(color: AppUi.muted(context), fontSize: 13),
              ),
            ),
            FilledButton.icon(
              onPressed: lan.isScanning ? null : () => lan.scanForServers(),
              icon: const Icon(Icons.radar),
              label: Text(lan.isScanning ? 'Scanning…' : 'Scan LAN'),
            ),
          ],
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
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: alpha(ok ? const Color(0xFF45D483) : const Color(0xFFEF4444), 0.12),
        border: Border.all(
          color: alpha(ok ? const Color(0xFF45D483) : const Color(0xFFEF4444), 0.4),
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            ok ? Icons.check_circle_outline : Icons.error_outline,
            color: ok ? const Color(0xFF45D483) : const Color(0xFFEF4444),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  ok
                      ? 'Connected with ${s.hostname} — success'
                      : 'Connection to ${s.hostname} — failed',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  s.displayName,
                  style: TextStyle(
                    fontSize: 12,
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

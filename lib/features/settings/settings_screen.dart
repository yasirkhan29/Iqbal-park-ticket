import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/shared_widgets.dart';
import '../../models/store_settings.dart';
import '../../providers/app_controller.dart';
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
    final StoreSettings ts = settingsProvider.settingsOrFallback;

    return ReportPageBody(
      children: <Widget>[
        const ReportPageHeader(
          title: 'Settings',
          subtitle:
              'Local printer options plus the ticket format loaded from the server.',
          icon: Icons.settings_outlined,
        ),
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
                      fillColor: alpha(Colors.white, 0.08),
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
                  _kv('Logo URL', ts.logoUrl.isEmpty ? 'Not available' : ts.logoUrl),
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

  Widget _logoFallback() {
    return Container(
      width: 84,
      height: 84,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: alpha(Colors.white, 0.08),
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
        color: alpha(Colors.white, 0.06),
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 100,
            child: Text(
              k,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xB3FFFFFF),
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

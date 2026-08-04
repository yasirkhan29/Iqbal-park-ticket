import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/lan_network_provider.dart';
import '../services/lan_connectivity_service.dart';
import '../services/sync_service.dart';
import 'glass_feedback.dart';
import 'shared_widgets.dart';

/// Compact LAN role + hostname connection + pending-sync indicator.
class LanSyncBadge extends StatelessWidget {
  const LanSyncBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final LanConnectivityService lanLink =
        context.watch<LanConnectivityService>();
    final LanNetworkProvider network = context.watch<LanNetworkProvider>();
    final SyncService sync = context.watch<SyncService>();
    // Require a real hub link — don't treat stale "connected" as online.
    final bool online = network.isServer
        ? network.isConnected
        : (lanLink.lanAvailable &&
            network.status == LanConnectionStatus.connected);
    final int pending = sync.pendingCount;

    final Color dot = online
        ? AppUi.accent
        : network.isReconnecting
            ? const Color(0xFFF59E0B)
            : AppUi.danger;
    final String roleTag = network.isServer ? 'SRV' : 'CLI';
    final String hostBit = network.isServer
        ? network.localHostname
        : (network.pairedServer?.hostname ?? 'no server');

    final String label;
    if (network.isServer) {
      label = online ? '$roleTag · $hostBit' : '$roleTag · offline';
    } else if (network.status == LanConnectionStatus.connected) {
      label = pending > 0
          ? '$roleTag · $hostBit · $pending'
          : '$roleTag · $hostBit';
    } else if (network.status == LanConnectionStatus.reconnecting) {
      label = '$roleTag · waiting…';
    } else if (network.status == LanConnectionStatus.failed) {
      label = '$roleTag · failed';
    } else if (network.pairedServer != null) {
      label = online
          ? '$roleTag · $hostBit'
          : '$roleTag · ${network.pairedServer!.hostname}';
    } else {
      label = online
          ? (pending > 0 ? 'LAN · $pending pending' : 'LAN Online')
          : (pending > 0 ? 'Offline · $pending' : 'Offline · Hive');
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () async {
          await network.recheckConnection();
          await lanLink.checkNow();
          if (lanLink.lanAvailable) {
            await sync.syncPending();
          }
          if (!context.mounted) return;
          showGlassSnackBar(
            context,
            network.statusMessage ??
                (lanLink.lanAvailable
                    ? 'LAN online. Pending: ${sync.pendingCount}'
                    : 'LAN down — Hive mode. Queued: ${sync.pendingCount}'),
          );
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: AppUi.surface(context),
            border: Border.all(color: AppUi.border(context)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: dot,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: AppUi.ink(context),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (sync.isSyncing) ...<Widget>[
                const SizedBox(width: 8),
                SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.6,
                    color: AppUi.accent,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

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
          await sync.syncPending();
          if (!context.mounted) return;
          final bool sent = sync.lastBatchSent > 0 && sync.pendingCount == 0;
          showGlassSnackBar(
            context,
            lanLink.isOffline
                ? 'Offline Hive mode. Queued: ${sync.pendingCount}'
                : sent
                    ? 'Online ho gaya. Data send ho gaya.'
                    : sync.pendingCount > 0
                        ? 'Online ho gaya. Sending ${sync.pendingCount} queued…'
                        : 'Online ho gaya.',
            duration: const Duration(seconds: 4),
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

/// Shows a snackbar when LAN or online POS comes back, and after queued data is sent.
class SyncOnlineSnackListener extends StatefulWidget {
  const SyncOnlineSnackListener({super.key});

  @override
  State<SyncOnlineSnackListener> createState() => _SyncOnlineSnackListenerState();
}

class _SyncOnlineSnackListenerState extends State<SyncOnlineSnackListener> {
  bool _bootstrapped = false;
  bool _hadLan = false;
  bool _hadPos = false;
  bool _awaitingSync = false;
  bool _cameOnline = false;
  int _seenGen = 0;
  bool _scheduled = false;

  void _schedule(VoidCallback fn) {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      fn();
    });
  }

  void _announce({required int sent, required bool lanUp, required bool posUp}) {
    final String link;
    if (lanUp && posUp) {
      link = 'Server aur web online ho gaya.';
    } else if (lanUp) {
      link = 'Server online ho gaya.';
    } else if (posUp) {
      link = 'Web online ho gaya.';
    } else {
      link = 'Online ho gaya.';
    }
    final String message = sent > 0 ? '$link Data send ho gaya.' : link;
    showGlassSnackBar(
      context,
      message,
      duration: const Duration(seconds: 4),
    );
  }

  void _evaluate(LanConnectivityService lan, SyncService sync) {
    final bool lanUp = lan.lanAvailable;
    final bool posUp = lan.posAvailable;

    if (!_bootstrapped) {
      _bootstrapped = true;
      _hadLan = lanUp;
      _hadPos = posUp;
      _seenGen = sync.noticeGeneration;
      return;
    }

    final bool lanJustUp = lanUp && !_hadLan;
    final bool posJustUp = posUp && !_hadPos;
    if (lanJustUp || posJustUp) {
      _cameOnline = true;
      if (sync.isSyncing || sync.pendingCount > 0) {
        _awaitingSync = true;
      } else {
        final int sent =
            sync.noticeGeneration > _seenGen ? sync.lastBatchSent : 0;
        _seenGen = sync.noticeGeneration;
        _cameOnline = false;
        _announce(sent: sent, lanUp: lanJustUp, posUp: posJustUp);
      }
    }

    if (_cameOnline && _awaitingSync && !sync.isSyncing) {
      final int sent =
          sync.noticeGeneration > _seenGen ? sync.lastBatchSent : 0;
      _seenGen = sync.noticeGeneration;
      _awaitingSync = false;
      _cameOnline = false;
      _announce(sent: sent, lanUp: lanUp, posUp: posUp);
    }

    _hadLan = lanUp;
    _hadPos = posUp;
  }

  @override
  Widget build(BuildContext context) {
    final LanConnectivityService lan =
        context.watch<LanConnectivityService>();
    final SyncService sync = context.watch<SyncService>();
    _schedule(() => _evaluate(lan, sync));
    return const SizedBox.shrink();
  }
}

/// ParkPass LAN discovery + local hub ports.
abstract final class LanConstants {
  /// HTTP API / health on the machine running as Server.
  static const int httpPort = 8787;

  /// UDP broadcast discovery port.
  static const int discoveryPort = 8788;

  static const String discoverMagic = 'PARKPASS_WHO';
  static const String appId = 'parkpass';

  static String hubBaseUrl(String hostname, {int port = httpPort}) {
    final String host = hostname.trim();
    return 'http://$host:$port';
  }

  static const String ingestPath = '/parkpass/ingest';

  /// Atomic ticket token allocation so every client PC shares one sequence.
  static const String allocateTicketsPath = '/parkpass/allocate-tickets';

  static Uri healthUri(String hostname, {int port = httpPort}) {
    return Uri.parse('${hubBaseUrl(hostname, port: port)}/parkpass/health');
  }

  static Uri ingestUri(String hostname, {int port = httpPort}) {
    return Uri.parse('${hubBaseUrl(hostname, port: port)}$ingestPath');
  }

  static bool isIpv4(String host) {
    final List<String> parts = host.trim().split('.');
    if (parts.length != 4) return false;
    for (final String part in parts) {
      final int? n = int.tryParse(part);
      if (n == null || n < 0 || n > 255) return false;
    }
    return true;
  }

  /// Parses `192.168.0.100`, `192.168.0.100:8787`, or `http://192.168.0.100:8787/`.
  static ({String host, int port}) parseHostPort(
    String raw, {
    int defaultPort = httpPort,
  }) {
    final String text = raw.trim();
    if (text.isEmpty) {
      return (host: '', port: defaultPort);
    }
    final Uri? uri = Uri.tryParse(
      text.contains('://') ? text : 'http://$text',
    );
    if (uri != null && uri.host.isNotEmpty) {
      return (
        host: uri.host,
        port: uri.hasPort ? uri.port : defaultPort,
      );
    }
    return (host: text, port: defaultPort);
  }
}

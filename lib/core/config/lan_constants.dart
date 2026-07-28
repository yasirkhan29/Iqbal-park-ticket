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

  static Uri healthUri(String hostname, {int port = httpPort}) {
    return Uri.parse('${hubBaseUrl(hostname, port: port)}/parkpass/health');
  }
}

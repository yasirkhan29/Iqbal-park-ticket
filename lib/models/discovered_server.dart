/// A ParkPass hub found on the LAN (prefer [hostname] over raw IP).
class DiscoveredServer {
  const DiscoveredServer({
    required this.hostname,
    required this.httpPort,
    required this.displayName,
    this.replyFromIp,
    this.connected = false,
  });

  factory DiscoveredServer.fromJson(
    Map<String, dynamic> json, {
    String? replyFromIp,
  }) {
    final String advertisedIp = (json['ipv4'] ?? '').toString().trim();
    final String? ip = (replyFromIp != null && replyFromIp.trim().isNotEmpty)
        ? replyFromIp.trim()
        : (advertisedIp.isEmpty ? null : advertisedIp);
    return DiscoveredServer(
      hostname: (json['hostname'] ?? '').toString().trim(),
      httpPort: int.tryParse((json['httpPort'] ?? '8787').toString()) ?? 8787,
      displayName: (json['displayName'] ?? json['hostname'] ?? 'ParkPass Server')
          .toString()
          .trim(),
      replyFromIp: ip,
    );
  }

  final String hostname;
  final int httpPort;
  final String displayName;
  final String? replyFromIp;
  final bool connected;

  String get baseUrl => 'http://$connectHost:$httpPort';

  /// Prefer IPv4 for TCP (works on a direct cable with no DNS). Hostname is
  /// display-only unless no IP was seen.
  String get connectHost {
    final String? ip = replyFromIp?.trim();
    if (ip != null && ip.isNotEmpty) return ip;
    return hostname;
  }

  DiscoveredServer copyWith({
    bool? connected,
    String? replyFromIp,
    bool clearReplyFromIp = false,
  }) {
    return DiscoveredServer(
      hostname: hostname,
      httpPort: httpPort,
      displayName: displayName,
      replyFromIp:
          clearReplyFromIp ? null : (replyFromIp ?? this.replyFromIp),
      connected: connected ?? this.connected,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'hostname': hostname,
      'httpPort': httpPort,
      'displayName': displayName,
      'replyFromIp': replyFromIp,
    };
  }

  @override
  bool operator ==(Object other) {
    return other is DiscoveredServer &&
        other.hostname.toLowerCase() == hostname.toLowerCase() &&
        other.httpPort == httpPort;
  }

  @override
  int get hashCode => Object.hash(hostname.toLowerCase(), httpPort);
}

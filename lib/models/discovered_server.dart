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
    return DiscoveredServer(
      hostname: (json['hostname'] ?? '').toString().trim(),
      httpPort: int.tryParse((json['httpPort'] ?? '8787').toString()) ?? 8787,
      displayName: (json['displayName'] ?? json['hostname'] ?? 'ParkPass Server')
          .toString()
          .trim(),
      replyFromIp: replyFromIp,
    );
  }

  final String hostname;
  final int httpPort;
  final String displayName;
  final String? replyFromIp;
  final bool connected;

  String get baseUrl => 'http://$hostname:$httpPort';

  /// Prefer computer name; fall back to IP only if hostname empty.
  String get connectHost =>
      hostname.isNotEmpty ? hostname : (replyFromIp ?? '');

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

enum LanRole {
  server,
  client,
}

extension LanRoleLabel on LanRole {
  String get label {
    switch (this) {
      case LanRole.server:
        return 'Server';
      case LanRole.client:
        return 'Client';
    }
  }
}

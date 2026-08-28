import 'install_http_overrides_stub.dart'
    if (dart.library.io) 'install_http_overrides_io.dart' as impl;

/// Windows/desktop Flutter uses BoringSSL, not the Windows certificate store.
/// If the POS host sends an incomplete chain, login fails with
/// CERTIFICATE_VERIFY_FAILED — this installs a host-scoped workaround.
void installPosHttpOverrides() => impl.installPosHttpOverrides();

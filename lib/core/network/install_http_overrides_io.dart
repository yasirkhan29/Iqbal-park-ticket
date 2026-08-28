import 'dart:io';

import '../config/api_config.dart';

/// Trust the configured POS HTTPS host when the server omits an intermediate CA.
/// Other hosts still use normal certificate verification.
class PosHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final HttpClient client = super.createHttpClient(context);
    client.badCertificateCallback =
        (X509Certificate cert, String host, int port) {
      return _isPosApiHost(host);
    };
    return client;
  }
}

bool _isPosApiHost(String host) {
  try {
    final String expected = Uri.parse(ApiConfig.posBaseUrl).host.toLowerCase();
    if (expected.isEmpty) return false;
    return host.toLowerCase() == expected;
  } catch (_) {
    return false;
  }
}

void installPosHttpOverrides() {
  HttpOverrides.global = PosHttpOverrides();
}

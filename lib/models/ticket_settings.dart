/// Ticket format settings (loaded from the backend in production).
class TicketSettings {
  const TicketSettings({
    required this.parkName,
    required this.address,
    required this.phone,
    required this.footerLine1,
    required this.footerLine2,
    required this.currency,
    required this.logoAssetPath,
  });

  final String parkName;
  final String address;
  final String phone;
  final String footerLine1;
  final String footerLine2;
  final String currency;
  final String logoAssetPath;
}

/// Read-only branch (comes from server).
class Branch {
  const Branch({
    required this.id,
    required this.name,
    required this.city,
    required this.address,
    this.phone = '',
  });

  final String id;
  final String name;
  final String city;
  final String address;
  final String phone;
}

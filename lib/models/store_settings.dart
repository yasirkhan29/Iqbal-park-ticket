class StoreSettings {
  const StoreSettings({
    required this.id,
    required this.storeName,
    required this.address,
    required this.email,
    required this.phone,
    required this.logoUrl,
  });

  factory StoreSettings.fromJson(Map<String, dynamic> json) {
    return StoreSettings(
      id: (json['id'] ?? '').toString(),
      storeName: (json['store_name'] ?? '').toString().trim(),
      address: (json['address'] ?? '').toString().trim(),
      email: (json['email'] ?? '').toString().trim(),
      phone: (json['phone'] ?? '').toString().trim(),
      logoUrl: (json['logo'] ?? '').toString().trim(),
    );
  }

  factory StoreSettings.fallback() {
    return const StoreSettings(
      id: 'local-fallback',
      storeName: 'Iqbal Park',
      address: 'Circular Rd, Lahore',
      email: 'softpitchinfo@gmail.com',
      phone: '042-11122233',
      logoUrl: '',
    );
  }

  final String id;
  final String storeName;
  final String address;
  final String email;
  final String phone;
  final String logoUrl;

  bool get hasLogo => logoUrl.isNotEmpty;
}

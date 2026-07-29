/// Park branch / counter location.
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

  Branch copyWith({
    String? id,
    String? name,
    String? city,
    String? address,
    String? phone,
  }) {
    return Branch(
      id: id ?? this.id,
      name: name ?? this.name,
      city: city ?? this.city,
      address: address ?? this.address,
      phone: phone ?? this.phone,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'city': city,
      'address': address,
      'phone': phone,
    };
  }

  factory Branch.fromJson(Map<String, dynamic> json) {
    return Branch(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      city: (json['city'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
    );
  }
}

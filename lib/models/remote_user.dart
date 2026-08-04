import 'staff_user.dart';

class RemoteUser {
  const RemoteUser({
    required this.id,
    required this.name,
    required this.pictureUrl,
    required this.username,
    required this.passwordHash,
    required this.role,
    this.permissions = const <String>[],
  });

  factory RemoteUser.fromJson(Map<String, dynamic> json) {
    final dynamic rawPermissions = json['permissions'];
    final List<String> permissions = rawPermissions is List
        ? rawPermissions
            .map((Object? p) => (p ?? '').toString().trim())
            .where((String p) => p.isNotEmpty)
            .toList()
        : const <String>[];

    return RemoteUser(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString().trim(),
      pictureUrl: (json['picture'] ?? '').toString().trim(),
      username: (json['username'] ?? '').toString().trim(),
      passwordHash: (json['password'] ?? '').toString().trim().toLowerCase(),
      role: (json['role'] ?? '').toString().trim(),
      permissions: permissions,
    );
  }

  final String id;
  final String name;
  final String pictureUrl;
  final String username;
  final String passwordHash;
  final String role;
  final List<String> permissions;

  String get displayRole => role.isEmpty ? 'Staff' : role;
  bool get hasPicture => pictureUrl.isNotEmpty;

  StaffUser toStaffUser(String branchId) {
    return StaffUser(
      id: id,
      username: username,
      displayName: name.isEmpty ? username : name,
      role: displayRole,
      branchId: branchId,
      permissions: permissions,
    );
  }
}

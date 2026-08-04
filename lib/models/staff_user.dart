/// Read-only staff user (comes from server).
class StaffUser {
  const StaffUser({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
    required this.branchId,
    this.isActive = true,
    this.permissions = const <String>[],
  });

  final String id;
  final String username;
  final String displayName;
  final String role;
  final String branchId;
  final bool isActive;

  /// Permission keys from `/mobile/userlist` (e.g. `ticket_booking`, `settings`).
  final List<String> permissions;

  static String normalizePermission(String raw) =>
      raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_');

  bool hasPermission(String key) {
    final String target = normalizePermission(key);
    if (target.isEmpty) return false;
    return permissions.any(
      (String p) => normalizePermission(p) == target,
    );
  }

  bool hasAnyPermission(Iterable<String> keys) =>
      keys.any(hasPermission);

  /// Allows negative cart qty (return / refund lines).
  /// Available to every logged-in cashier (same as Ticket Return tab).
  bool get canProcessReturn => true;
}

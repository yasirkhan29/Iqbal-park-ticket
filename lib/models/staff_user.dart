/// Read-only staff user (comes from server).
class StaffUser {
  const StaffUser({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
    required this.branchId,
    this.isActive = true,
  });

  final String id;
  final String username;
  final String displayName;
  final String role;
  final String branchId;
  final bool isActive;
}

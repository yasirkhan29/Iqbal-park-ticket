import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/shared_widgets.dart';
import '../../models/branch.dart';
import '../../models/remote_user.dart';
import '../../providers/app_controller.dart';
import '../../providers/user_directory_provider.dart';
import '../reports/report_layout.dart';

/// Read-only Users screen (data comes from server).
class UsersScreen extends StatelessWidget {
  const UsersScreen({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final UserDirectoryProvider userProvider =
        context.watch<UserDirectoryProvider>();
    final List<RemoteUser> users = userProvider.users;
    final int activeCount = users.length;

    return ReportPageBody(
      children: <Widget>[
        const ReportPageHeader(
          title: 'Users',
          subtitle: 'Live users loaded from the server.',
          icon: Icons.people_alt_outlined,
        ),
        ReportStatsRow(
          items: <ReportStatItem>[
            ReportStatItem(
              label: 'Total Users',
              value: '${users.length}',
              icon: Icons.people_alt_outlined,
              accent: const Color(0xFF5CD6FF),
            ),
            ReportStatItem(
              label: 'Active',
              value: '$activeCount',
              icon: Icons.check_circle_outline,
              accent: const Color(0xFF2ED47A),
            ),
            ReportStatItem(
              label: 'Branches Linked',
              value: '${controller.branches.length}',
              icon: Icons.store_outlined,
              accent: const Color(0xFFFFB155),
            ),
          ],
        ),
        ReportCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ReportSectionTitle(
                title: 'Staff Directory',
                subtitle: userProvider.isLoading && users.isEmpty
                    ? 'Loading users from server'
                    : '${users.length} users',
              ),
              const SizedBox(height: 12),
              if (userProvider.isLoading && users.isEmpty)
                const Center(child: CircularProgressIndicator())
              else if (userProvider.error != null && users.isEmpty)
                Column(
                  children: <Widget>[
                    ReportEmptyState(message: userProvider.error!),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () =>
                            context.read<UserDirectoryProvider>().load(force: true),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ),
                  ],
                )
              else if (users.isEmpty)
                const ReportEmptyState(message: 'No users available.')
              else ...<Widget>[
                ...users.map((RemoteUser u) {
                  final Branch b = controller.branches.firstWhere(
                    (Branch branch) => branch.id == controller.currentBranchId,
                    orElse: () => controller.branches.first,
                  );
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: alpha(Colors.white, 0.06),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: alpha(Colors.white, 0.12)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          _avatar(u),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        u.name.isEmpty ? u.username : u.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ),
                                    StatusPill(
                                      label: 'Active',
                                      color: const Color(0xFF2ED47A),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Email: ${u.username}',
                                  style: TextStyle(
                                    color: alpha(Colors.white, 0.82),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Role: ${u.displayRole}',
                                  style: TextStyle(
                                    color: alpha(Colors.white, 0.82),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'User ID: ${u.id}',
                                  style: TextStyle(
                                    color: alpha(Colors.white, 0.68),
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Branch: ${b.name}',
                                  style: TextStyle(
                                    color: alpha(Colors.white, 0.68),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _avatar(RemoteUser user) {
    if (user.hasPicture) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.network(
          user.pictureUrl,
          width: 54,
          height: 54,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _fallbackAvatar(user),
        ),
      );
    }
    return _fallbackAvatar(user);
  }

  Widget _fallbackAvatar(RemoteUser user) {
    final String letter =
        (user.name.isNotEmpty ? user.name : user.username).substring(0, 1).toUpperCase();
    return Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        color: alpha(const Color(0xFF5CD6FF), 0.18),
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
      ),
    );
  }
}

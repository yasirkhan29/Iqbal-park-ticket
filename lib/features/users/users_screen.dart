import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/shared_widgets.dart';
import '../../models/remote_user.dart';
import '../../providers/app_controller.dart';
import '../../providers/user_directory_provider.dart';
import '../reports/report_layout.dart';

/// Read-only Users screen (data comes from server) — compact 7-up grid.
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
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ReportSectionTitle(
                title: 'Staff Directory',
                subtitle: userProvider.isLoading && users.isEmpty
                    ? 'Loading users from server'
                    : '${users.length} users · 7 per row',
              ),
              const SizedBox(height: 10),
              if (userProvider.isLoading && users.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (userProvider.error != null && users.isEmpty)
                Column(
                  children: <Widget>[
                    ReportEmptyState(message: userProvider.error!),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => context
                            .read<UserDirectoryProvider>()
                            .load(force: true),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ),
                  ],
                )
              else if (users.isEmpty)
                const ReportEmptyState(message: 'No users available.')
              else
                LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints c) {
                    // Prefer 7 columns; step down only when the row is too narrow.
                    final int cols = c.maxWidth >= 980
                        ? 7
                        : c.maxWidth >= 820
                            ? 6
                            : c.maxWidth >= 660
                                ? 5
                                : c.maxWidth >= 500
                                    ? 4
                                    : c.maxWidth >= 360
                                        ? 3
                                        : 2;
                    const double gap = 8;
                    final double tileW =
                        (c.maxWidth - gap * (cols - 1)) / cols;

                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: users.map((RemoteUser u) {
                        return SizedBox(
                          width: tileW,
                          child: _UserTile(user: u),
                        );
                      }).toList(),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile({required this.user});

  final RemoteUser user;

  @override
  Widget build(BuildContext context) {
    final String title = user.name.isEmpty ? user.username : user.name;

    return Container(
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
      decoration: BoxDecoration(
        color: AppUi.fill(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppUi.border(context)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          _Avatar(user: user),
          const SizedBox(height: 4),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 11,
              height: 1.15,
              color: AppUi.ink(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            user.displayRole,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 9,
              height: 1.15,
              fontWeight: FontWeight.w600,
              color: AppUi.muted(context),
            ),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: alpha(const Color(0xFF2ED47A), 0.12),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: alpha(const Color(0xFF2ED47A), 0.28),
              ),
            ),
            child: const Text(
              'Active',
              style: TextStyle(
                color: Color(0xFF2ED47A),
                fontWeight: FontWeight.w700,
                fontSize: 9,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.user});

  final RemoteUser user;

  @override
  Widget build(BuildContext context) {
    if (user.hasPicture) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network(
          user.pictureUrl,
          width: 32,
          height: 32,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _FallbackAvatar(user: user),
        ),
      );
    }
    return _FallbackAvatar(user: user);
  }
}

class _FallbackAvatar extends StatelessWidget {
  const _FallbackAvatar({required this.user});

  final RemoteUser user;

  @override
  Widget build(BuildContext context) {
    final String source =
        user.name.isNotEmpty ? user.name : user.username;
    final String letter =
        source.isNotEmpty ? source.substring(0, 1).toUpperCase() : '?';
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: alpha(const Color(0xFF5CD6FF), 0.18),
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
      ),
    );
  }
}

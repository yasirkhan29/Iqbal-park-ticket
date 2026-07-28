import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/widgets/shared_widgets.dart';

/// Shared Soft-UI style card used across all report screens.
class ReportCard extends StatelessWidget {
  const ReportCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          width: double.infinity,
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: dark ? alpha(Colors.white, 0.12) : alpha(Colors.white, 0.86),
            border: Border.all(color: alpha(Colors.white, dark ? 0.18 : 0.65)),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: alpha(
                  dark ? const Color(0xFF0D2A30) : const Color(0xFF8AA8AE),
                  dark ? 0.25 : 0.14,
                ),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Compact page title used by Order / Summary / Closing reports.
class ReportPageHeader extends StatelessWidget {
  const ReportPageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.icon = Icons.assessment_outlined,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: alpha(const Color(0xFF2ED47A), 0.16),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: const Color(0xFF2ED47A)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: dark ? Colors.white : const Color(0xFF1A3A3E),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.35,
                  color: dark
                      ? const Color(0xB3FFFFFF)
                      : const Color(0xFF5A7478),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ReportStatItem {
  const ReportStatItem({
    required this.label,
    required this.value,
    this.icon = Icons.insights_outlined,
    this.accent = const Color(0xFF2ED47A),
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accent;
}

/// Equal-width KPI row for report screens.
class ReportStatsRow extends StatelessWidget {
  const ReportStatsRow({super.key, required this.items});

  final List<ReportStatItem> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final int cols = c.maxWidth > 1000
            ? items.length.clamp(1, 4)
            : c.maxWidth > 640
                ? 2
                : 1;
        final double gap = 12;
        final double w =
            cols == 1 ? c.maxWidth : (c.maxWidth - gap * (cols - 1)) / cols;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: items
              .map(
                (ReportStatItem item) => SizedBox(
                  width: w,
                  child: ReportCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: alpha(item.accent, 0.16),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(item.icon, color: item.accent, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                item.label,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? const Color(0xB3FFFFFF)
                                      : const Color(0xFF6A8084),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.value,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }
}

/// Standard scrollable report page body with consistent spacing.
class ReportPageBody extends StatelessWidget {
  const ReportPageBody({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < children.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 14),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Section title used inside report content cards.
class ReportSectionTitle extends StatelessWidget {
  const ReportSectionTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (subtitle != null) ...<Widget>[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: 12,
                    color: dark
                        ? const Color(0xB3FFFFFF)
                        : const Color(0xFF6A8084),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Table header cell.
class ReportTh extends StatelessWidget {
  const ReportTh(this.label, {super.key, this.end = false, this.flex = 1});

  final String label;
  final bool end;
  final int flex;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      flex: flex,
      child: Text(
        label.toUpperCase(),
        textAlign: end ? TextAlign.right : TextAlign.left,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
          color: dark ? const Color(0x99FFFFFF) : const Color(0xFF6A8084),
        ),
      ),
    );
  }
}

class ReportEmptyState extends StatelessWidget {
  const ReportEmptyState({
    super.key,
    required this.message,
    this.icon = Icons.inbox_outlined,
  });

  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36),
      child: Column(
        children: <Widget>[
          Icon(
            icon,
            size: 36,
            color: dark ? const Color(0x66FFFFFF) : const Color(0x6690A4A8),
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: dark ? const Color(0xB3FFFFFF) : const Color(0xFF6A8084),
            ),
          ),
        ],
      ),
    );
  }
}

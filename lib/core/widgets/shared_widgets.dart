import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/app_enums.dart';
import '../../models/store_settings.dart';
import '../../providers/store_settings_provider.dart';

Color alpha(Color color, double opacity) {
  return color.withValues(alpha: opacity);
}

bool _isDarkMode(BuildContext context) {
  return Theme.of(context).brightness == Brightness.dark;
}

/// Minimal UI color helpers (theme-aware ink / fills / borders).
class AppUi {
  static const Color accent = Color(0xFF168E68);
  static const Color accentBright = Color(0xFF2ED47A);
  static const Color danger = Color(0xFFE5484D);

  static bool dark(BuildContext context) => _isDarkMode(context);

  static Color bg(BuildContext context) =>
      dark(context) ? const Color(0xFF101413) : const Color(0xFFF4F5F4);

  static Color surface(BuildContext context) =>
      dark(context) ? const Color(0xFF1A1F1D) : Colors.white;

  static Color ink(BuildContext context) =>
      dark(context) ? const Color(0xFFF3F5F4) : const Color(0xFF121A18);

  static Color muted(BuildContext context) =>
      dark(context) ? const Color(0xFF9AA6A2) : const Color(0xFF5B6B66);

  static Color border(BuildContext context) =>
      dark(context) ? const Color(0xFF2C3532) : const Color(0xFFE3E8E6);

  static Color fill(BuildContext context) =>
      dark(context) ? alpha(Colors.white, 0.06) : const Color(0xFFF0F2F1);

  static Color fillStrong(BuildContext context) =>
      dark(context) ? alpha(Colors.white, 0.10) : const Color(0xFFE7EBE9);
}

class FeatureChip extends StatelessWidget {
  const FeatureChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppUi.fill(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppUi.border(context)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: AppUi.ink(context),
        ),
      ),
    );
  }
}

/// Solid surface panel (keeps GlassPane name for compatibility).
class GlassPane extends StatelessWidget {
  const GlassPane({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: AppUi.surface(context),
        border: Border.all(color: AppUi.border(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: DefaultTextStyle(
        style: TextStyle(
          color: AppUi.ink(context),
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        child: IconTheme(
          data: IconThemeData(color: AppUi.ink(context)),
          child: Padding(
            padding: padding,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// App background. Use [showImage] on login for the park photo.
class ParkBackground extends StatelessWidget {
  const ParkBackground({
    super.key,
    required this.child,
    this.showImage = false,
  });

  final Widget child;
  final bool showImage;

  @override
  Widget build(BuildContext context) {
    if (!showImage) {
      return ColoredBox(
        color: AppUi.bg(context),
        child: child,
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        const Image(
          image: AssetImage('lib/assets/parkback.jpg'),
          fit: BoxFit.cover,
        ),
        ColoredBox(color: alpha(Colors.black, 0.28)),
        child,
      ],
    );
  }
}

class GlowOrb extends StatelessWidget {
  const GlowOrb({super.key, required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(width: size, height: size),
    );
  }
}

class InfoPill extends StatelessWidget {
  const InfoPill({
    super.key,
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppUi.fill(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppUi.border(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 18, color: AppUi.ink(context)),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              label,
              style: TextStyle(color: AppUi.ink(context)),
            ),
          ),
        ],
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: alpha(color, 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: alpha(color, 0.28)),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class SectionHeaderCard extends StatelessWidget {
  const SectionHeaderCard({
    super.key,
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return GlassPane(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: AppUi.ink(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: TextStyle(color: AppUi.muted(context)),
          ),
        ],
      ),
    );
  }
}

class MetricCard extends StatelessWidget {
  const MetricCard({
    super.key,
    required this.width,
    required this.title,
    required this.value,
    required this.icon,
    required this.accent,
  });

  final double width;
  final String title;
  final String value;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: GlassPane(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            CircleAvatar(
              backgroundColor: alpha(accent, 0.12),
              child: Icon(icon, color: accent),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              style: TextStyle(color: AppUi.muted(context)),
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: AppUi.ink(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SummaryRow extends StatelessWidget {
  const SummaryRow({
    super.key,
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final double value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
                color: AppUi.ink(context),
              ),
            ),
          ),
          Text(
            'PKR ${value.toStringAsFixed(0)}',
            style: TextStyle(
              fontSize: emphasize ? 22 : 16,
              fontWeight: FontWeight.w700,
              color: emphasize ? AppUi.accent : AppUi.ink(context),
            ),
          ),
        ],
      ),
    );
  }
}

class StepperRow extends StatelessWidget {
  const StepperRow({
    super.key,
    required this.label,
    required this.count,
    required this.onChanged,
  });

  final String label;
  final int count;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppUi.fill(context),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppUi.border(context)),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: TextStyle(color: AppUi.ink(context)),
              ),
            ),
            IconButton(
              onPressed: count == 0 ? null : () => onChanged(count - 1),
              icon: const Icon(Icons.remove_circle_outline),
            ),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppUi.ink(context),
              ),
            ),
            IconButton(
              onPressed: () => onChanged(count + 1),
              icon: const Icon(Icons.add_circle_outline),
            ),
          ],
        ),
      ),
    );
  }
}

class RevenueBar extends StatelessWidget {
  const RevenueBar({
    super.key,
    required this.name,
    required this.amount,
    required this.max,
    required this.color,
  });

  final String name;
  final double amount;
  final double max;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final double fill = max == 0 ? 0 : amount / max;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(name, style: TextStyle(color: AppUi.ink(context))),
            ),
            Text(
              'PKR ${amount.toStringAsFixed(0)}',
              style: TextStyle(color: AppUi.muted(context)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: fill,
            minHeight: 8,
            backgroundColor: AppUi.fillStrong(context),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class GlassTextField extends StatelessWidget {
  const GlassTextField({
    super.key,
    required this.controller,
    required this.label,
    required this.icon,
    this.obscureText = false,
    this.onChanged,
    this.keyboardType,
    this.inputFormatters,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool obscureText;
  final ValueChanged<String>? onChanged;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      onChanged: onChanged,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      style: TextStyle(color: AppUi.ink(context)),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: AppUi.muted(context)),
        prefixIcon: Icon(icon, color: AppUi.muted(context)),
        filled: true,
        fillColor: AppUi.fill(context),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppUi.border(context)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppUi.accent, width: 1.5),
        ),
      ),
    );
  }
}

class AppTopBar extends StatelessWidget {
  const AppTopBar({
    super.key,
    required this.operatorName,
    required this.branchName,
    required this.compact,
    required this.onLogout,
    required this.isDarkMode,
    required this.onToggleTheme,
    this.onMenuPressed,
    this.phone = false,
  });

  final String operatorName;
  final String branchName;
  final bool compact;
  final bool phone;
  final VoidCallback? onMenuPressed;
  final VoidCallback onLogout;
  final bool isDarkMode;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    return GlassPane(
      padding: EdgeInsets.symmetric(
        horizontal: phone ? 10 : 18,
        vertical: phone ? 8 : 14,
      ),
      child: Row(
        children: <Widget>[
          if (onMenuPressed != null) ...<Widget>[
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onMenuPressed,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: AppUi.fill(context),
                    border: Border.all(color: AppUi.border(context)),
                  ),
                  child: Icon(
                    Icons.menu_rounded,
                    color: AppUi.ink(context),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
          ],
          const Icon(
            Icons.confirmation_number_outlined,
            color: AppUi.accent,
          ),
          const SizedBox(width: 8),
          Text(
            'ParkPass',
            style: TextStyle(
              fontSize: phone ? 18 : 22,
              fontWeight: FontWeight.w700,
              color: AppUi.ink(context),
            ),
          ),
          const Spacer(),
          if (!compact && !phone)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppUi.fill(context),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppUi.border(context)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.store_outlined, size: 16, color: AppUi.muted(context)),
                  const SizedBox(width: 6),
                  Text(
                    branchName,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppUi.ink(context),
                    ),
                  ),
                ],
              ),
            ),
          if (!phone) const SizedBox(width: 10),
          IconButton(
            onPressed: onToggleTheme,
            tooltip: isDarkMode ? 'Light mode' : 'Dark mode',
            icon: Icon(
              isDarkMode ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              color: AppUi.ink(context),
            ),
          ),
          CircleAvatar(
            radius: phone ? 16 : 20,
            backgroundColor: alpha(AppUi.accent, 0.12),
            child: Text(
              operatorName.isNotEmpty
                  ? operatorName.substring(0, 1).toUpperCase()
                  : 'O',
              style: TextStyle(
                color: AppUi.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (!phone) ...<Widget>[
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                operatorName,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppUi.ink(context),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              onPressed: onLogout,
              icon: Icon(Icons.logout, color: AppUi.ink(context)),
              tooltip: 'Logout',
            ),
          ],
        ],
      ),
    );
  }
}

/// Phone / tablet navigation drawer.
class AppNavDrawer extends StatelessWidget {
  const AppNavDrawer({
    super.key,
    required this.current,
    required this.operatorName,
    required this.branchName,
    required this.isDarkMode,
    required this.onChanged,
    required this.onLogout,
    required this.onToggleTheme,
    this.menuSections,
  });

  final AppSection current;
  final String operatorName;
  final String branchName;
  final bool isDarkMode;
  final ValueChanged<AppSection> onChanged;
  final VoidCallback onLogout;
  final VoidCallback onToggleTheme;
  final List<AppSection>? menuSections;

  @override
  Widget build(BuildContext context) {
    final double width = MediaQuery.sizeOf(context).width;
    final double drawerWidth = (width * 0.82).clamp(260.0, 320.0);

    return Drawer(
      width: drawerWidth,
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
          child: AppSideMenuPanel(
            current: current,
            operatorName: operatorName,
            branchName: branchName,
            isDarkMode: isDarkMode,
            onChanged: onChanged,
            onLogout: onLogout,
            onToggleTheme: onToggleTheme,
            menuSections: menuSections,
          ),
        ),
      ),
    );
  }
}

class AppSideMenuPanel extends StatelessWidget {
  const AppSideMenuPanel({
    super.key,
    required this.current,
    required this.operatorName,
    required this.branchName,
    required this.isDarkMode,
    required this.onChanged,
    required this.onLogout,
    required this.onToggleTheme,
    this.menuSections,
  });

  final AppSection current;
  final String operatorName;
  final String branchName;
  final bool isDarkMode;
  final ValueChanged<AppSection> onChanged;
  final VoidCallback onLogout;
  final VoidCallback onToggleTheme;

  /// When set, only these sections appear in the drawer (permission-filtered).
  final List<AppSection>? menuSections;

  @override
  Widget build(BuildContext context) {
    final StoreSettings settings =
        context.watch<StoreSettingsProvider>().settingsOrFallback;
    final String brandName =
        settings.storeName.trim().isEmpty ? 'ParkPass' : settings.storeName;
    final List<AppSection> sections =
        menuSections ?? AppSectionX.menuSections;

    return GlassPane(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              _DrawerBrandLogo(settings: settings),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      brandName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppUi.ink(context),
                      ),
                    ),
                    Text(
                      branchName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppUi.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: isDarkMode ? 'Light mode' : 'Dark mode',
                onPressed: onToggleTheme,
                icon: Icon(
                  isDarkMode
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                  color: AppUi.ink(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: AppUi.fill(context),
              border: Border.all(color: AppUi.border(context)),
            ),
            child: Row(
              children: <Widget>[
                CircleAvatar(
                  radius: 16,
                  backgroundColor: alpha(AppUi.accent, 0.14),
                  child: Text(
                    operatorName.isNotEmpty
                        ? operatorName.substring(0, 1).toUpperCase()
                        : 'O',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppUi.accent,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    operatorName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppUi.ink(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: AppUi.border(context)),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.builder(
              itemCount: sections.length,
              itemBuilder: (BuildContext context, int index) {
                final AppSection section = sections[index];
                final bool active = section == current;
                final Color muted = AppUi.muted(context);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => onChanged(section),
                      borderRadius: BorderRadius.circular(8),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          color: active
                              ? alpha(AppUi.accent, 0.12)
                              : Colors.transparent,
                          border: Border.all(
                            color: active
                                ? alpha(AppUi.accent, 0.35)
                                : Colors.transparent,
                          ),
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              section.icon,
                              size: 20,
                              color: active ? AppUi.accent : muted,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                section.label,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: active ? AppUi.ink(context) : muted,
                                ),
                              ),
                            ),
                            if (active)
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: AppUi.accent,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: onLogout,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: alpha(AppUi.danger, 0.08),
                border: Border.all(color: alpha(AppUi.danger, 0.22)),
              ),
              child: const Row(
                children: <Widget>[
                  Icon(Icons.logout, size: 20, color: AppUi.danger),
                  SizedBox(width: 10),
                  Text(
                    'Logout',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppUi.danger,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AppSidebar extends StatelessWidget {
  const AppSidebar({
    super.key,
    required this.current,
    required this.onChanged,
    required this.onLogout,
    this.menuSections,
  });

  final AppSection current;
  final ValueChanged<AppSection> onChanged;
  final VoidCallback onLogout;
  final List<AppSection>? menuSections;

  @override
  Widget build(BuildContext context) {
    final List<AppSection> sections =
        menuSections ?? AppSectionX.menuSections;
    return SizedBox(
      width: 228,
      child: GlassPane(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: sections.map((AppSection section) {
                    final bool active = section == current;
                    final Color muted = AppUi.muted(context);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => onChanged(section),
                          borderRadius: BorderRadius.circular(8),
                          hoverColor: alpha(AppUi.accent, 0.08),
                          splashColor: alpha(AppUi.accent, 0.14),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              color: active
                                  ? alpha(AppUi.accent, 0.12)
                                  : Colors.transparent,
                              border: Border.all(
                                color: active
                                    ? alpha(AppUi.accent, 0.35)
                                    : Colors.transparent,
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                Container(
                                  width: 3,
                                  height: 18,
                                  margin: const EdgeInsets.only(right: 10),
                                  decoration: BoxDecoration(
                                    color: active
                                        ? AppUi.accent
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                                Icon(
                                  section.icon,
                                  size: 18,
                                  color: active ? AppUi.accent : muted,
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Text(
                                    section.label,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: active
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color:
                                          active ? AppUi.ink(context) : muted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Divider(height: 1, color: AppUi.border(context)),
            const SizedBox(height: 6),
            InkWell(
              onTap: onLogout,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: alpha(AppUi.danger, 0.08),
                  border: Border.all(color: alpha(AppUi.danger, 0.22)),
                ),
                child: const Row(
                  children: <Widget>[
                    Icon(Icons.logout, size: 20, color: AppUi.danger),
                    SizedBox(width: 10),
                    Text(
                      'Logout',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppUi.danger,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerBrandLogo extends StatelessWidget {
  const _DrawerBrandLogo({required this.settings});

  final StoreSettings settings;

  static const String _assetLogo = 'lib/assets/logoofpark.jpg';

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: alpha(AppUi.accent, 0.10),
        border: Border.all(color: alpha(AppUi.accent, 0.28)),
      ),
      clipBehavior: Clip.antiAlias,
      child: settings.hasLogo
          ? Image.network(
              settings.logoUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _assetOrIcon(),
            )
          : _assetOrIcon(),
    );
  }

  Widget _assetOrIcon() {
    return Image.asset(
      _assetLogo,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => const Icon(
        Icons.park,
        color: AppUi.accent,
      ),
    );
  }
}

class CompactTabs extends StatelessWidget {
  const CompactTabs({
    super.key,
    required this.current,
    required this.onChanged,
    this.menuSections,
  });

  final AppSection current;
  final ValueChanged<AppSection> onChanged;
  final List<AppSection>? menuSections;

  @override
  Widget build(BuildContext context) {
    final List<AppSection> sections =
        menuSections ?? AppSectionX.menuSections;
    return GlassPane(
      padding: const EdgeInsets.all(10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: sections.map((AppSection section) {
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                selected: section == current,
                label: Text(section.label),
                onSelected: (_) => onChanged(section),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

import 'dart:ui';

import 'package:flutter/material.dart';

import '../../models/app_enums.dart';

Color alpha(Color color, double opacity) {
  return color.withValues(alpha: opacity);
}

bool _isDarkMode(BuildContext context) {
  return Theme.of(context).brightness == Brightness.dark;
}

class FeatureChip extends StatelessWidget {
  const FeatureChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final bool isDarkMode = _isDarkMode(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: alpha(Colors.white, isDarkMode ? 0.20 : 0.34),
        borderRadius: BorderRadius.circular(999),
        border:
            Border.all(color: alpha(Colors.white, isDarkMode ? 0.28 : 0.42)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: isDarkMode ? Colors.white : const Color(0xFF17373C),
        ),
      ),
    );
  }
}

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
    final bool isDarkMode = _isDarkMode(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(34),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(34),
            border: Border.all(
              color: alpha(Colors.white, isDarkMode ? 0.42 : 0.54),
            ),
            gradient: LinearGradient(
              colors: <Color>[
                alpha(Colors.white, isDarkMode ? 0.34 : 0.50),
                alpha(
                  isDarkMode ? Colors.white : const Color(0xFFE9F7F8),
                  isDarkMode ? 0.20 : 0.28,
                ),
                if (!isDarkMode) alpha(const Color(0xFF17373C), 0.10),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: alpha(
                  isDarkMode
                      ? const Color(0xFF245B67)
                      : const Color(0xFF77A9AF),
                  isDarkMode ? 0.18 : 0.16,
                ),
                blurRadius: 44,
                offset: const Offset(0, 24),
              ),
            ],
          ),
          child: Stack(
            children: <Widget>[
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: Container(
                  height: 1.2,
                  color: alpha(Colors.white, isDarkMode ? 0.36 : 0.52),
                ),
              ),
              Positioned(
                left: -20,
                top: -30,
                child: GlowOrb(
                  size: 120,
                  color: alpha(Colors.white, isDarkMode ? 0.18 : 0.24),
                ),
              ),
              Padding(
                padding: padding,
                child: child,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ParkBackground extends StatelessWidget {
  const ParkBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bool isDarkMode = _isDarkMode(context);
    return Container(
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF3E747A) : const Color(0xFFE0F7F8),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const Positioned.fill(
            child: Image(
              image: AssetImage('lib/assets/parkback.jpg'),
              fit: BoxFit.cover,
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[
                    alpha(const Color(0xFFB5EFE7), isDarkMode ? 0.16 : 0.28),
                    alpha(const Color(0xFF7BC4D5), isDarkMode ? 0.10 : 0.18),
                    alpha(const Color(0xFF194A44), isDarkMode ? 0.28 : 0.12),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[
                    alpha(Colors.white, isDarkMode ? 0.06 : 0.20),
                    Colors.transparent,
                    alpha(Colors.black, isDarkMode ? 0.18 : 0.06),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
          Positioned(
            left: -120,
            top: -70,
            child: GlowOrb(
              size: 340,
              color: alpha(const Color(0xFFDDFBF2), isDarkMode ? 0.36 : 0.48),
            ),
          ),
          Positioned(
            right: -100,
            top: 40,
            child: GlowOrb(
              size: 360,
              color: alpha(const Color(0xFF77CFEA), isDarkMode ? 0.20 : 0.26),
            ),
          ),
          Positioned(
            bottom: -80,
            left: 140,
            child: GlowOrb(
              size: 320,
              color: alpha(const Color(0xFF7BCB83), isDarkMode ? 0.18 : 0.20),
            ),
          ),
          Positioned(
            right: 90,
            bottom: -40,
            child: GlowOrb(
              size: 260,
              color: alpha(const Color(0xFFF5D58B), isDarkMode ? 0.16 : 0.20),
            ),
          ),
          Positioned(
            left: -40,
            bottom: -20,
            child: _SoftLeaf(
              width: 180,
              height: 260,
              color: alpha(const Color(0xFF2D7554), isDarkMode ? 0.14 : 0.10),
            ),
          ),
          Positioned(
            right: 20,
            bottom: -30,
            child: _SoftLeaf(
              width: 140,
              height: 220,
              color: alpha(const Color(0xFF295E46), isDarkMode ? 0.10 : 0.08),
            ),
          ),
          child,
        ],
      ),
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
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: <Color>[color, Colors.transparent],
          ),
        ),
      ),
    );
  }
}

class _SoftLeaf extends StatelessWidget {
  const _SoftLeaf({
    required this.width,
    required this.height,
    required this.color,
  });

  final double width;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -.35,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(width),
            topRight: Radius.circular(width * .3),
            bottomLeft: Radius.circular(width * .2),
            bottomRight: Radius.circular(width),
          ),
          gradient: LinearGradient(
            colors: <Color>[
              color,
              alpha(color, 0.06),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
      ),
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
    final bool isDarkMode = _isDarkMode(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: alpha(Colors.white, isDarkMode ? 0.12 : 0.32),
        borderRadius: BorderRadius.circular(18),
        border:
            Border.all(color: alpha(Colors.white, isDarkMode ? 0.18 : 0.38)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            icon,
            size: 18,
            color: isDarkMode ? Colors.white : const Color(0xFF17373C),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: isDarkMode ? Colors.white : const Color(0xFF17373C),
              ),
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: alpha(color, 0.18),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: alpha(color, 0.35)),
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
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(subtitle),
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
              backgroundColor: alpha(accent, 0.2),
              child: Icon(icon, color: accent),
            ),
            const SizedBox(height: 18),
            Text(title, style: const TextStyle(color: Color(0xB3FFFFFF))),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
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
    final bool isDarkMode = _isDarkMode(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            'PKR ${value.toStringAsFixed(0)}',
            style: TextStyle(
              fontSize: emphasize ? 22 : 16,
              fontWeight: FontWeight.w800,
              color: emphasize
                  ? const Color(0xFF2ED47A)
                  : (isDarkMode ? Colors.white : const Color(0xFF17373C)),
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
    final bool isDarkMode = _isDarkMode(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: alpha(Colors.white, isDarkMode ? 0.05 : 0.26),
          borderRadius: BorderRadius.circular(18),
          border:
              Border.all(color: alpha(Colors.white, isDarkMode ? 0.10 : 0.30)),
        ),
        child: Row(
          children: <Widget>[
            Expanded(child: Text(label)),
            IconButton(
              onPressed: count == 0 ? null : () => onChanged(count - 1),
              icon: const Icon(Icons.remove_circle_outline),
            ),
            Text(
              '$count',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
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
            Expanded(child: Text(name)),
            Text('PKR ${amount.toStringAsFixed(0)}'),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: fill,
            minHeight: 10,
            backgroundColor: alpha(Colors.white, 0.08),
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
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool obscureText;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final bool isDarkMode = _isDarkMode(context);
    return TextField(
      controller: controller,
      obscureText: obscureText,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(
          icon,
          color: isDarkMode ? Colors.white : const Color(0xFF17373C),
        ),
        filled: true,
        fillColor: alpha(Colors.white, isDarkMode ? 0.06 : 0.34),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(
            color: alpha(Colors.white, isDarkMode ? 0.12 : 0.36),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xFF2ED47A)),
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
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: alpha(Colors.white, 0.16),
                    border: Border.all(
                      color: alpha(Colors.white, 0.40),
                    ),
                  ),
                  child: const Icon(
                    Icons.menu_rounded,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
          ],
          const Icon(
            Icons.confirmation_number_outlined,
            color: Color(0xFF1E9F72),
          ),
          const SizedBox(width: 8),
          Text(
            'ParkPass',
            style: TextStyle(
              fontSize: phone ? 18 : 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const Spacer(),
          if (!compact && !phone)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: alpha(Colors.white, 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(Icons.store_outlined, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    branchName,
                    style: const TextStyle(fontWeight: FontWeight.w600),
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
            ),
          ),
          CircleAvatar(
            radius: phone ? 16 : 20,
            backgroundColor: alpha(Colors.white, 0.10),
            child: Text(
              operatorName.isNotEmpty
                  ? operatorName.substring(0, 1).toUpperCase()
                  : 'O',
            ),
          ),
          if (!phone) ...<Widget>[
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                operatorName,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              onPressed: onLogout,
              icon: const Icon(Icons.logout),
              tooltip: 'Logout',
            ),
          ],
        ],
      ),
    );
  }
}

/// Phone / tablet navigation drawer (glass style).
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
  });

  final AppSection current;
  final String operatorName;
  final String branchName;
  final bool isDarkMode;
  final ValueChanged<AppSection> onChanged;
  final VoidCallback onLogout;
  final VoidCallback onToggleTheme;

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
            onClose: () => Navigator.of(context).maybePop(),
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
    required this.onClose,
  });

  final AppSection current;
  final String operatorName;
  final String branchName;
  final bool isDarkMode;
  final ValueChanged<AppSection> onChanged;
  final VoidCallback onLogout;
  final VoidCallback onToggleTheme;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return GlassPane(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: alpha(const Color(0xFF2ED47A), 0.22),
                  border: Border.all(
                    color: alpha(const Color(0xFF2ED47A), 0.45),
                  ),
                ),
                child: const Icon(
                  Icons.park,
                  color: Color(0xFF2ED47A),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'ParkPass',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      branchName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDarkMode
                            ? alpha(Colors.white, 0.72)
                            : const Color(0xFF3A555A),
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
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: onClose,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: alpha(Colors.white, isDarkMode ? 0.08 : 0.28),
            ),
            child: Row(
              children: <Widget>[
                CircleAvatar(
                  radius: 16,
                  backgroundColor: alpha(const Color(0xFF2ED47A), 0.25),
                  child: Text(
                    operatorName.isNotEmpty
                        ? operatorName.substring(0, 1).toUpperCase()
                        : 'O',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    operatorName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: alpha(Colors.white, 0.18)),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.builder(
              itemCount: AppSection.values.length,
              itemBuilder: (BuildContext context, int index) {
                final AppSection section = AppSection.values[index];
                final bool active = section == current;
                final Color muted = isDarkMode
                    ? alpha(Colors.white, 0.72)
                    : const Color(0xFF3A555A);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => onChanged(section),
                      borderRadius: BorderRadius.circular(12),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: active
                              ? alpha(const Color(0xFF2ED47A), 0.30)
                              : Colors.transparent,
                          border: Border.all(
                            color: active
                                ? alpha(const Color(0xFF2ED47A), 0.55)
                                : Colors.transparent,
                          ),
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              section.icon,
                              size: 20,
                              color: active ? const Color(0xFF2ED47A) : muted,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                section.label,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: active
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                  color: active
                                      ? (isDarkMode
                                          ? Colors.white
                                          : const Color(0xFF0F2F32))
                                      : muted,
                                ),
                              ),
                            ),
                            if (active)
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: Color(0xFF2ED47A),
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
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: alpha(const Color(0xFFFF6B6B), 0.12),
                border: Border.all(
                  color: alpha(const Color(0xFFFF6B6B), 0.28),
                ),
              ),
              child: const Row(
                children: <Widget>[
                  Icon(Icons.logout, size: 20, color: Color(0xFFFF6B6B)),
                  SizedBox(width: 10),
                  Text(
                    'Logout',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFFF6B6B),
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
  });

  final AppSection current;
  final ValueChanged<AppSection> onChanged;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final bool isDarkMode = _isDarkMode(context);
    return SizedBox(
      width: 228,
      child: GlassPane(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: AppSection.values.map((AppSection section) {
                    final bool active = section == current;
                    final Color muted = isDarkMode
                        ? alpha(Colors.white, 0.72)
                        : const Color(0xFF3A555A);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => onChanged(section),
                          borderRadius: BorderRadius.circular(10),
                          hoverColor: alpha(const Color(0xFF2ED47A), 0.10),
                          splashColor: alpha(const Color(0xFF2ED47A), 0.18),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              color: active
                                  ? alpha(const Color(0xFF2ED47A), 0.34)
                                  : Colors.transparent,
                              border: Border.all(
                                color: active
                                    ? alpha(const Color(0xFF2ED47A), 0.55)
                                    : Colors.transparent,
                                width: 1.2,
                              ),
                              boxShadow: active
                                  ? <BoxShadow>[
                                      BoxShadow(
                                        color: alpha(
                                            const Color(0xFF2ED47A), 0.22),
                                        blurRadius: 12,
                                        offset: const Offset(0, 4),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Row(
                              children: <Widget>[
                                Container(
                                  width: 3,
                                  height: 18,
                                  margin: const EdgeInsets.only(right: 10),
                                  decoration: BoxDecoration(
                                    color: active
                                        ? const Color(0xFF2ED47A)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                Icon(
                                  section.icon,
                                  size: 18,
                                  color:
                                      active ? const Color(0xFF2ED47A) : muted,
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Text(
                                    section.label,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: active
                                          ? FontWeight.w800
                                          : FontWeight.w500,
                                      color: active
                                          ? (isDarkMode
                                              ? Colors.white
                                              : const Color(0xFF0F2F32))
                                          : muted,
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
            Divider(height: 1, color: alpha(Colors.white, 0.18)),
            const SizedBox(height: 6),
            InkWell(
              onTap: onLogout,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: alpha(const Color(0xFFFF6B6B), 0.12),
                  border: Border.all(
                    color: alpha(const Color(0xFFFF6B6B), 0.28),
                  ),
                ),
                child: const Row(
                  children: <Widget>[
                    Icon(Icons.logout, size: 20, color: Color(0xFFFF6B6B)),
                    SizedBox(width: 10),
                    Text(
                      'Logout',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFFF6B6B),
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

class CompactTabs extends StatelessWidget {
  const CompactTabs({
    super.key,
    required this.current,
    required this.onChanged,
  });

  final AppSection current;
  final ValueChanged<AppSection> onChanged;

  @override
  Widget build(BuildContext context) {
    return GlassPane(
      padding: const EdgeInsets.all(10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: AppSection.values.map((AppSection section) {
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

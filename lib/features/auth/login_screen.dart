import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config/api_config.dart';
import '../../core/widgets/glass_button.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/lan_role.dart';
import '../../models/remote_user.dart';
import '../../models/staff_user.dart';
import '../../models/store_settings.dart';
import '../../providers/app_controller.dart';
import '../../providers/lan_network_provider.dart';
import '../../providers/store_settings_provider.dart';
import '../../providers/user_directory_provider.dart';
import '../settings/settings_screen.dart';

/// Temporary staff email/password picker on login. Set to false before store install.
const bool kShowStaffLoginPicker = false;

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.onLogin,
    required this.isDarkMode,
    required this.onToggleTheme,
  });

  final ValueChanged<StaffUser> onLogin;
  final bool isDarkMode;
  final VoidCallback onToggleTheme;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _user = TextEditingController();
  final TextEditingController _pass = TextEditingController();
  final TextEditingController _lanIp = TextEditingController();
  String? _errorText;
  bool _obscure = true;
  bool _loading = false;
  bool _lanConnecting = false;

  @override
  void initState() {
    super.initState();
    // Pull logo + store_name from {posBaseUrl}/mobile/settinginfo
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!ApiConfig.hasPosBaseUrl) return;
      context.read<StoreSettingsProvider>().load(force: true);
    });
  }

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    _lanIp.dispose();
    super.dispose();
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => SettingsScreen(
          controller: context.read<AppController>(),
          standalone: true,
        ),
      ),
    );
    if (!mounted) return;
    if (ApiConfig.hasPosBaseUrl) {
      await context.read<UserDirectoryProvider>().load(force: true);
      if (!mounted) return;
      await context.read<StoreSettingsProvider>().load(force: true);
      if (!mounted) return;
      setState(() => _errorText = null);
    } else {
      setState(() {});
    }
  }

  Future<void> _connectLan() async {
    if (_lanConnecting) return;
    final String ip = _lanIp.text.trim();
    if (ip.isEmpty) {
      setState(() => _errorText = 'Enter the server IP, e.g. 192.168.0.100');
      return;
    }
    setState(() {
      _errorText = null;
      _lanConnecting = true;
    });
    try {
      final LanNetworkProvider lan = context.read<LanNetworkProvider>();
      final UserDirectoryProvider users =
          context.read<UserDirectoryProvider>();
      final StoreSettingsProvider settings =
          context.read<StoreSettingsProvider>();
      if (!lan.isClient) {
        await lan.setRole(LanRole.client);
      }
      final bool ok = await lan.connectByAddress(ip);
      if (!mounted) return;
      if (ok) {
        await users.load(force: true);
        await settings.load(force: true);
      } else {
        setState(() {
          _errorText = lan.statusMessage ?? 'Could not reach $ip';
        });
      }
    } finally {
      if (mounted) setState(() => _lanConnecting = false);
    }
  }

  void _fillStaff(RemoteUser staff) {
    setState(() {
      _user.text = staff.username;
      _pass.text = staff.passwordHash;
      _obscure = false;
      _errorText = null;
    });
  }

  Future<void> _submit() async {
    if (_loading) return;
    if (!ApiConfig.hasPosBaseUrl) {
      setState(() {
        _errorText =
            'Pehle Settings (top left) mein POS Base URL add karein, phir login karein.';
      });
      return;
    }
    if (_user.text.trim().isEmpty || _pass.text.trim().isEmpty) {
      setState(() => _errorText = 'Please enter email and password.');
      return;
    }

    final UserDirectoryProvider userProvider =
        context.read<UserDirectoryProvider>();
    setState(() {
      _errorText = null;
      _loading = true;
    });

    try {
      final authenticated = await userProvider.authenticate(
        username: _user.text.trim(),
        password: _pass.text,
      );
      if (!mounted) return;

      if (authenticated == null) {
        debugPrint(
          'LoginScreen: invalid credentials for ${_user.text.trim()}',
        );
        final bool noUsers = userProvider.users.isEmpty;
        setState(() {
          _loading = false;
          if (noUsers) {
            _errorText = kIsWeb
                ? 'Users load nahi hue (browser CORS). Windows app use karein, ya neeche LAN IP se Connect karein.'
                : 'Users load nahi hue. Pehle LAN server se Connect karein.';
          } else {
            _errorText = 'Invalid email or password.';
          }
        });
        return;
      }

      setState(() => _loading = false);
      debugPrint('LoginScreen: login success for ${authenticated.username}');
      widget.onLogin(authenticated.toStaffUser('br-1'));
    } catch (error, stackTrace) {
      debugPrint('LoginScreen._submit failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorText = 'Unable to verify users right now.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final UserDirectoryProvider userProvider =
        context.watch<UserDirectoryProvider>();
    final StoreSettings storeSettings =
        context.watch<StoreSettingsProvider>().settingsOrFallback;

    return ParkBackground(
      showImage: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Stack(
            children: <Widget>[
              Positioned(
                top: 8,
                left: 8,
                child: Material(
                  color: alpha(Colors.white, 0.88),
                  borderRadius: BorderRadius.circular(10),
                  child: IconButton(
                    onPressed: _openSettings,
                    tooltip: 'Settings',
                    icon: Icon(
                      Icons.settings_outlined,
                      color: AppUi.ink(context),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Material(
                  color: alpha(Colors.white, 0.88),
                  borderRadius: BorderRadius.circular(10),
                  child: IconButton(
                    onPressed: widget.onToggleTheme,
                    tooltip: widget.isDarkMode ? 'Light mode' : 'Dark mode',
                    icon: Icon(
                      widget.isDarkMode
                          ? Icons.dark_mode_outlined
                          : Icons.dark_mode_outlined,
                      color: AppUi.ink(context),
                    ),
                  ),
                ),
              ),
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final bool wide = constraints.maxWidth >= 980;
                  final double maxWidth = wide ? 1060 : 540;

                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: maxWidth),
                        child: GlassPane(
                          padding: EdgeInsets.zero,
                          child: wide
                              ? Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          28,
                                          28,
                                          20,
                                          28,
                                        ),
                                        child: _BrandPanel(
                                          settings: storeSettings,
                                          embedded: true,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      width: 1,
                                      margin: const EdgeInsets.symmetric(
                                        vertical: 22,
                                      ),
                                      color: AppUi.border(context),
                                    ),
                                    Expanded(
                                      child: Align(
                                        alignment: Alignment.center,
                                        child: Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                            28,
                                            28,
                                            28,
                                            24,
                                          ),
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              maxWidth: 420,
                                            ),
                                            child: _LoginForm(
                                              user: _user,
                                              pass: _pass,
                                              obscure: _obscure,
                                              errorText: _errorText,
                                              loading: _loading,
                                              usersLoading:
                                                  userProvider.isLoading &&
                                                      !userProvider.hasLoaded,
                                              users: userProvider.users,
                                              usersError: userProvider.error,
                                              onToggleObscure: () => setState(
                                                () => _obscure = !_obscure,
                                              ),
                                              onPickStaff: _fillStaff,
                                              onSubmit: _submit,
                                              lanIp: _lanIp,
                                              lanConnecting: _lanConnecting,
                                              onConnectLan: _connectLan,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        22,
                                        22,
                                        22,
                                        18,
                                      ),
                                      child: _BrandPanel(
                                        compact: true,
                                        settings: storeSettings,
                                        embedded: true,
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 22,
                                      ),
                                      child: Divider(
                                        height: 1,
                                        color: AppUi.border(context),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        22,
                                        18,
                                        22,
                                        18,
                                      ),
                                      child: _LoginForm(
                                        user: _user,
                                        pass: _pass,
                                        obscure: _obscure,
                                        errorText: _errorText,
                                        loading: _loading,
                                        usersLoading: userProvider.isLoading &&
                                            !userProvider.hasLoaded,
                                        users: userProvider.users,
                                        usersError: userProvider.error,
                                        onToggleObscure: () => setState(
                                          () => _obscure = !_obscure,
                                        ),
                                        onPickStaff: _fillStaff,
                                        onSubmit: _submit,
                                        lanIp: _lanIp,
                                        lanConnecting: _lanConnecting,
                                        onConnectLan: _connectLan,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel({
    required this.settings,
    this.compact = false,
    this.embedded = false,
  });

  final StoreSettings settings;
  final bool compact;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final Widget brandBlock = Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _BrandLogo(
          settings: settings,
          size: compact ? 56 : 78,
        ),
        SizedBox(height: compact ? 10 : 14),
        Text(
          settings.storeName.isEmpty ? 'PARKPASS' : settings.storeName,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppUi.ink(context),
            fontSize: compact ? 26 : 38,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.0,
          ),
        ),
        // if (settings.address.isNotEmpty && !compact) ...<Widget>[
        //   const SizedBox(height: 8),
        //   Text(
        //     settings.address,
        //     textAlign: TextAlign.center,
        //     style: TextStyle(
        //       color: AppUi.muted(context),
        //       fontSize: 14,
        //       height: 1.3,
        //       fontWeight: FontWeight.w500,
        //     ),
        //   ),
        // ],
      ],
    );

    if (embedded) {
      return Center(child: brandBlock);
    }

    return Align(
      alignment: compact ? Alignment.topCenter : Alignment.center,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 18 : 22,
            vertical: compact ? 16 : 18,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: AppUi.surface(context),
            border: Border.all(color: AppUi.border(context)),
          ),
          child: brandBlock,
        ),
      ),
    );
  }
}

class _BrandLogo extends StatelessWidget {
  const _BrandLogo({
    required this.settings,
    required this.size,
  });

  final StoreSettings settings;
  final double size;

  @override
  Widget build(BuildContext context) {
    final double width = size * 1.45;
    if (settings.hasLogo) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: width,
          height: size,
          child: ColoredBox(
            color: AppUi.fill(context),
            child: Image.network(
              settings.logoUrl,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
              loadingBuilder: (
                BuildContext context,
                Widget child,
                ImageChunkEvent? progress,
              ) {
                if (progress == null) return child;
                return Center(
                  child: SizedBox(
                    width: size * 0.35,
                    height: size * 0.35,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppUi.accent,
                      value: progress.expectedTotalBytes != null
                          ? progress.cumulativeBytesLoaded /
                              progress.expectedTotalBytes!
                          : null,
                    ),
                  ),
                );
              },
              errorBuilder: (_, __, ___) =>
                  _fallbackLogo(context, width: width),
            ),
          ),
        ),
      );
    }
    return _fallbackLogo(context, width: width);
  }

  Widget _fallbackLogo(BuildContext context, {required double width}) {
    return Container(
      width: width,
      height: size,
      decoration: BoxDecoration(
        color: alpha(AppUi.accent, 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: alpha(AppUi.accent, 0.28)),
      ),
      child: Icon(
        Icons.storefront_outlined,
        color: AppUi.accent,
        size: size * 0.48,
      ),
    );
  }
}

class _LoginForm extends StatelessWidget {
  const _LoginForm({
    required this.user,
    required this.pass,
    required this.obscure,
    required this.errorText,
    required this.loading,
    required this.usersLoading,
    required this.users,
    required this.usersError,
    required this.onToggleObscure,
    required this.onPickStaff,
    required this.onSubmit,
    required this.lanIp,
    required this.lanConnecting,
    required this.onConnectLan,
  });

  final TextEditingController user;
  final TextEditingController pass;
  final bool obscure;
  final String? errorText;
  final bool loading;
  final bool usersLoading;
  final List<RemoteUser> users;
  final String? usersError;
  final VoidCallback onToggleObscure;
  final ValueChanged<RemoteUser> onPickStaff;
  final VoidCallback onSubmit;
  final TextEditingController lanIp;
  final bool lanConnecting;
  final VoidCallback onConnectLan;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Sign in',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: AppUi.ink(context),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'No internet needed if users are already saved on this PC, or after you connect to the LAN server in Settings.',
          style: TextStyle(
            color: AppUi.muted(context),
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'Email',
          style: TextStyle(
            color: AppUi.muted(context),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: user,
          keyboardType: TextInputType.emailAddress,
          style: TextStyle(color: AppUi.ink(context)),
          decoration: _fieldDecoration(
            context,
            hint: 'Enter your email',
            icon: Icons.alternate_email_outlined,
          ),
          onSubmitted: (_) => onSubmit(),
        ),
        const SizedBox(height: 14),
        Text(
          'Password',
          style: TextStyle(
            color: AppUi.muted(context),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: pass,
          obscureText: obscure,
          style: TextStyle(color: AppUi.ink(context)),
          decoration: _fieldDecoration(
            context,
            hint: 'Enter your password',
            icon: Icons.lock_outline,
            suffix: IconButton(
              icon: Icon(
                obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                color: AppUi.muted(context),
              ),
              onPressed: onToggleObscure,
            ),
          ),
          onSubmitted: (_) => onSubmit(),
        ),
        if (errorText != null) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            errorText!,
            style: const TextStyle(color: AppUi.danger, fontSize: 13),
          ),
        ],
        if (!ApiConfig.hasPosBaseUrl) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            'POS Base URL missing. Open Settings (top left), add the base URL, then login.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: const Color(0xFFD97706),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        const SizedBox(height: 22),
        GlassButton(
          label: 'SIGN IN',
          expand: true,
          height: 52,
          loading: loading,
          onPressed: loading ? null : onSubmit,
        ),
        const SizedBox(height: 16),
        Text(
          usersLoading
              ? 'Loading users...'
              : usersError != null && users.isEmpty
                  ? usersError!
                  : users.isEmpty
                      ? 'No users yet. Open Settings (top left), set Server/Client, connect by IP, then try again.'
                      : '${users.length} staff can sign in'
                          '${usersError != null ? ' (offline cache)' : ''}.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: usersError != null && users.isEmpty
                ? const Color(0xFFD97706)
                : AppUi.muted(context),
            fontSize: 12,
          ),
        ),
        if (kShowStaffLoginPicker) ...<Widget>[
          const SizedBox(height: 12),
          _StaffLoginPicker(
            users: users,
            selectedUsername: user.text.trim(),
            onPickStaff: onPickStaff,
          ),
        ],
        const SizedBox(height: 16),
        Text(
          'Offline LAN (direct cable)',
          style: TextStyle(
            color: AppUi.muted(context),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                controller: lanIp,
                style: TextStyle(color: AppUi.ink(context)),
                decoration: _fieldDecoration(
                  context,
                  hint: '192.168.0.100',
                  icon: Icons.lan_outlined,
                ),
                onSubmitted: (_) => onConnectLan(),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 48,
              child: FilledButton(
                onPressed: lanConnecting ? null : onConnectLan,
                child: lanConnecting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Connect'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  InputDecoration _fieldDecoration(
    BuildContext context, {
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: alpha(AppUi.ink(context), 0.40)),
      prefixIcon: Icon(icon, color: AppUi.muted(context)),
      suffixIcon: suffix,
      filled: true,
      fillColor: AppUi.fill(context),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppUi.border(context)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppUi.accent, width: 1.5),
      ),
    );
  }
}

class _StaffLoginPicker extends StatelessWidget {
  const _StaffLoginPicker({
    required this.users,
    required this.selectedUsername,
    required this.onPickStaff,
  });

  final List<RemoteUser> users;
  final String selectedUsername;
  final ValueChanged<RemoteUser> onPickStaff;

  @override
  Widget build(BuildContext context) {
    if (users.isEmpty) {
      return Text(
        'Staff list empty — pehle LAN Connect ya internet se users load hon.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppUi.muted(context), fontSize: 12),
      );
    }

    RemoteUser? selected;
    for (final RemoteUser staff in users) {
      if (staff.username.toLowerCase() == selectedUsername.toLowerCase()) {
        selected = staff;
        break;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Dev: pick staff (email + password)',
          style: TextStyle(
            color: AppUi.muted(context),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<RemoteUser>(
          isExpanded: true,
          value: selected,
          hint: const Text('Select staff to fill login'),
          decoration: InputDecoration(
            filled: true,
            fillColor: AppUi.fill(context),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: AppUi.border(context)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppUi.accent, width: 1.5),
            ),
          ),
          items: users
              .map(
                (RemoteUser staff) => DropdownMenuItem<RemoteUser>(
                  value: staff,
                  child: Text(
                    '${staff.username}  ·  ${staff.passwordHash}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppUi.ink(context),
                      fontSize: 13,
                    ),
                  ),
                ),
              )
              .toList(),
          onChanged: (RemoteUser? staff) {
            if (staff != null) onPickStaff(staff);
          },
        ),
      ],
    );
  }
}

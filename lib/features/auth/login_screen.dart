import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/glass_button.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/staff_user.dart';
import '../../models/store_settings.dart';
import '../../providers/store_settings_provider.dart';
import '../../providers/user_directory_provider.dart';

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
  String? _errorText;
  bool _obscure = true;
  bool _loading = false;

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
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
        setState(() {
          _loading = false;
          _errorText = 'Invalid email or password.';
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
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Stack(
            children: <Widget>[
              Positioned(
                top: 8,
                right: 8,
                child: IconButton(
                  onPressed: widget.onToggleTheme,
                  tooltip: widget.isDarkMode ? 'Light mode' : 'Dark mode',
                  icon: Icon(
                    widget.isDarkMode
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                    color: Colors.white,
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
                                      color: alpha(Colors.white, 0.18),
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
                                                maxWidth: 420),
                                            child: _LoginForm(
                                              user: _user,
                                              pass: _pass,
                                              obscure: _obscure,
                                              errorText: _errorText,
                                              loading: _loading,
                                              usersLoading:
                                                  userProvider.isLoading &&
                                                      !userProvider.hasLoaded,
                                              usersCount:
                                                  userProvider.users.length,
                                              usersError: userProvider.error,
                                              onToggleObscure: () => setState(
                                                () => _obscure = !_obscure,
                                              ),
                                              onSubmit: _submit,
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
                                        color: alpha(Colors.white, 0.18),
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
                                        usersCount: userProvider.users.length,
                                        usersError: userProvider.error,
                                        onToggleObscure: () => setState(
                                          () => _obscure = !_obscure,
                                        ),
                                        onSubmit: _submit,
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
    final double headlineSize = compact
        ? 38
        : embedded
            ? 54
            : 64;
    final bool stackBrand = compact || embedded;

    final Widget brandBlock = stackBrand
        ? Column(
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
                  color: Colors.white,
                  fontSize: compact ? 26 : 38,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
              if (settings.address.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  settings.address,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: alpha(Colors.white, 0.78),
                    fontSize: compact ? 13 : 16,
                    height: 1.3,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              _BrandLogo(
                settings: settings,
                size: compact ? 56 : 78,
              ),
              SizedBox(width: compact ? 14 : 18),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      settings.storeName.isEmpty
                          ? 'PARKPASS'
                          : settings.storeName,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: compact ? 28 : 38,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                    if (settings.address.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        settings.address,
                        style: TextStyle(
                          color: alpha(Colors.white, 0.78),
                          fontSize: compact ? 14 : 16,
                          height: 1.3,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );

    final Widget headline = Text(
      'STAFF LOGIN',
      textAlign: TextAlign.center,
      style: TextStyle(
        color: Colors.white,
        fontSize: headlineSize,
        height: 0.98,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.5,
      ),
    );

    final Widget body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        brandBlock,
        SizedBox(height: compact ? 16 : 20),
        headline,
      ],
    );

    if (embedded) {
      return Center(child: body);
    }

    return Align(
      alignment: compact ? Alignment.topCenter : Alignment.center,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment:
            compact ? MainAxisAlignment.start : MainAxisAlignment.center,
        children: <Widget>[
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 18 : 22,
                    vertical: compact ? 16 : 18,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: alpha(Colors.white, 0.26)),
                    gradient: LinearGradient(
                      colors: <Color>[
                        alpha(Colors.white, 0.24),
                        alpha(const Color(0xFFE9F7F8), 0.18),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: alpha(const Color(0xFF194A44), 0.16),
                        blurRadius: 28,
                        offset: const Offset(0, 16),
                      ),
                    ],
                  ),
                  child: brandBlock,
                ),
              ),
            ),
          ),
          SizedBox(height: compact ? 16 : 20),
          headline,
        ],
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
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          width: width,
          height: size,
          child: ColoredBox(
            color: alpha(Colors.black, 0.10),
            child: Image.network(
              settings.logoUrl,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => _fallbackLogo(width: width),
            ),
          ),
        ),
      );
    }
    return _fallbackLogo(width: width);
  }

  Widget _fallbackLogo({required double width}) {
    return Container(
      width: width,
      height: size,
      decoration: BoxDecoration(
        color: alpha(const Color(0xFF2ED47A), 0.2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: alpha(const Color(0xFF2ED47A), 0.45)),
      ),
      child: Icon(
        Icons.storefront_outlined,
        color: const Color(0xFF2ED47A),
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
    required this.usersCount,
    required this.usersError,
    required this.onToggleObscure,
    required this.onSubmit,
  });

  final TextEditingController user;
  final TextEditingController pass;
  final bool obscure;
  final String? errorText;
  final bool loading;
  final bool usersLoading;
  final int usersCount;
  final String? usersError;
  final VoidCallback onToggleObscure;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Text(
          'Sign in',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Use any valid user from the live user list to continue.',
          style: TextStyle(
            color: alpha(Colors.white, 0.7),
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'Email',
          style: TextStyle(
            color: alpha(Colors.white, 0.75),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: user,
          keyboardType: TextInputType.emailAddress,
          style: const TextStyle(color: Color(0xFF17373C)),
          decoration: _fieldDecoration(
            hint: 'Enter your email',
            icon: Icons.alternate_email_outlined,
          ),
          onSubmitted: (_) => onSubmit(),
        ),
        const SizedBox(height: 14),
        Text(
          'Password',
          style: TextStyle(
            color: alpha(Colors.white, 0.75),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: pass,
          obscureText: obscure,
          style: const TextStyle(color: Color(0xFF17373C)),
          decoration: _fieldDecoration(
            hint: 'Enter your password',
            icon: Icons.lock_outline,
            suffix: IconButton(
              icon: Icon(
                obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                color: const Color(0xFF5A7A7E),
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
            style: const TextStyle(color: Color(0xFFFF8B8B), fontSize: 13),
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
              ? 'Loading users from server...'
              : usersError != null
                  ? usersError!
                  : '$usersCount live users can sign in.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: usersError != null
                ? const Color(0xFFFFB155)
                : alpha(Colors.white, 0.55),
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  InputDecoration _fieldDecoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: alpha(const Color(0xFF17373C), 0.45)),
      prefixIcon: Icon(icon, color: const Color(0xFF5A7A7E)),
      suffixIcon: suffix,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF2ED47A), width: 1.5),
      ),
    );
  }
}

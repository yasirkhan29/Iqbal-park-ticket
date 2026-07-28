import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'core/theme/app_theme.dart';
import 'features/auth/login_screen.dart';
import 'models/staff_user.dart';
import 'providers/app_controller.dart';
import 'providers/food_order_provider.dart';
import 'providers/store_settings_provider.dart';
import 'providers/user_directory_provider.dart';
import 'routes/app_shell.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final AppController _controller;
  late final FoodOrderProvider _foodOrderProvider;
  late final StoreSettingsProvider _storeSettingsProvider;
  late final UserDirectoryProvider _userDirectoryProvider;

  @override
  void initState() {
    super.initState();
    _controller = AppController();
    _controller.loadPersistedOrders();
    _foodOrderProvider = FoodOrderProvider()..load();
    _storeSettingsProvider = StoreSettingsProvider()..load();
    _userDirectoryProvider = UserDirectoryProvider()..load();
  }

  @override
  void dispose() {
    _foodOrderProvider.dispose();
    _userDirectoryProvider.dispose();
    _storeSettingsProvider.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: <SingleChildWidget>[
        ChangeNotifierProvider<FoodOrderProvider>.value(
          value: _foodOrderProvider,
        ),
        ChangeNotifierProvider<StoreSettingsProvider>.value(
          value: _storeSettingsProvider,
        ),
        ChangeNotifierProvider<UserDirectoryProvider>.value(
          value: _userDirectoryProvider,
        ),
      ],
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'Iqbal Park',
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: _controller.themeMode,
            home: _controller.isLoggedIn
                ? AppShell(controller: _controller)
                : LoginScreen(
                    onLogin: _handleLogin,
                    isDarkMode: _controller.isDarkMode,
                    onToggleTheme: _controller.toggleThemeMode,
                  ),
          );
        },
      ),
    );
  }

  void _handleLogin(StaffUser user) {
    _controller.loginStaffUser(user);
  }
}

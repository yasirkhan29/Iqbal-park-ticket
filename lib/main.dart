import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'core/config/api_config.dart';
import 'core/local/hive_database.dart';
import 'core/services/hive_local_store.dart';
import 'core/services/lan_connectivity_service.dart';
import 'core/services/sync_service.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/login_screen.dart';
import 'models/staff_user.dart';
import 'providers/app_controller.dart';
import 'providers/food_order_provider.dart';
import 'providers/lan_network_provider.dart';
import 'providers/store_settings_provider.dart';
import 'providers/user_directory_provider.dart';
import 'routes/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await HiveDatabase.init();
  ApiConfig.loadFromHive();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final HiveLocalStore _store;
  late final LanConnectivityService _connectivity;
  late final LanNetworkProvider _lanNetwork;
  late final SyncService _syncService;
  late final AppController _controller;
  late final FoodOrderProvider _foodOrderProvider;
  late final StoreSettingsProvider _storeSettingsProvider;
  late final UserDirectoryProvider _userDirectoryProvider;

  @override
  void initState() {
    super.initState();
    _store = HiveLocalStore();
    _connectivity = LanConnectivityService();
    _lanNetwork = LanNetworkProvider();
    _connectivity.attachLanNetwork(_lanNetwork);
    _syncService = SyncService(
      store: _store,
      connectivity: _connectivity,
    );
    _controller = AppController(
      store: _store,
      syncService: _syncService,
    );
    _foodOrderProvider = FoodOrderProvider(
      store: _store,
      connectivity: _connectivity,
      syncService: _syncService,
    );
    _storeSettingsProvider = StoreSettingsProvider(
      store: _store,
      connectivity: _connectivity,
    );
    _userDirectoryProvider = UserDirectoryProvider(
      store: _store,
      connectivity: _connectivity,
    );

    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await _controller.loadFromHive();
    await _lanNetwork.bootstrap();
    await _connectivity.start();
    _foodOrderProvider.load();
    _storeSettingsProvider.load();
    _userDirectoryProvider.load();
    if (_connectivity.lanAvailable) {
      _syncService.syncPending();
    }
  }

  @override
  void dispose() {
    _foodOrderProvider.dispose();
    _userDirectoryProvider.dispose();
    _storeSettingsProvider.dispose();
    _syncService.dispose();
    _lanNetwork.dispose();
    _connectivity.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: <SingleChildWidget>[
        ChangeNotifierProvider<LanNetworkProvider>.value(
          value: _lanNetwork,
        ),
        ChangeNotifierProvider<LanConnectivityService>.value(
          value: _connectivity,
        ),
        ChangeNotifierProvider<SyncService>.value(
          value: _syncService,
        ),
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

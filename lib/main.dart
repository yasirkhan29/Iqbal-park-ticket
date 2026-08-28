import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'core/config/api_config.dart';
import 'core/local/hive_database.dart';
import 'core/network/install_http_overrides.dart';
import 'core/services/hive_local_store.dart';
import 'core/services/lan_connectivity_service.dart';
import 'core/services/sync_service.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/login_screen.dart';
import 'models/staff_user.dart';
import 'providers/app_controller.dart';
import 'providers/food_order_provider.dart';
import 'providers/lan_network_provider.dart';
import 'providers/printer_provider.dart';
import 'providers/store_settings_provider.dart';
import 'providers/user_directory_provider.dart';
import 'features/reports/report_shell_bridge.dart';
import 'routes/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await HiveDatabase.init();
  ApiConfig.loadFromHive();
  installPosHttpOverrides();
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
  late final PrinterProvider _printerProvider;
  late final ReportShellBridge _reportShellBridge;

  bool _loggedIn = false;
  ThemeMode _themeMode = ThemeMode.light;

  @override
  void initState() {
    super.initState();
    _reportShellBridge = ReportShellBridge();
    _store = HiveLocalStore();
    _connectivity = LanConnectivityService();
    _lanNetwork = LanNetworkProvider(store: _store);
    _connectivity.attachLanNetwork(_lanNetwork);
    _syncService = SyncService(
      store: _store,
      connectivity: _connectivity,
    );
    _controller = AppController(
      store: _store,
      syncService: _syncService,
    );
    _lanNetwork.attachIngestHandler(_controller.ingestFromLan);
    _syncService.attachLanNetwork(_lanNetwork);
    _foodOrderProvider = FoodOrderProvider(
      store: _store,
      connectivity: _connectivity,
      syncService: _syncService,
    );
    _storeSettingsProvider = StoreSettingsProvider(store: _store);
    _userDirectoryProvider = UserDirectoryProvider(
      store: _store,
    );
    _printerProvider = PrinterProvider();

    _loggedIn = _controller.isLoggedIn;
    _themeMode = _controller.themeMode;
    // Only rebuild MaterialApp for login / theme — not for branch/order updates.
    _controller.addListener(_onSessionChanged);

    _bootstrap();
  }

  void _onSessionChanged() {
    final bool loggedIn = _controller.isLoggedIn;
    final ThemeMode themeMode = _controller.themeMode;
    if (loggedIn == _loggedIn && themeMode == _themeMode) {
      return;
    }
    if (!mounted) return;
    // Defer setState so we never swap home mid-build of a listener cascade.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (loggedIn == _loggedIn && themeMode == _themeMode) return;
      setState(() {
        _loggedIn = loggedIn;
        _themeMode = themeMode;
      });
    });
  }

  Future<void> _bootstrap() async {
    await _controller.loadFromHive();
    await _lanNetwork.bootstrap();
    await _connectivity.start();
    _foodOrderProvider.load();
    _storeSettingsProvider.load();
    _userDirectoryProvider.load();
    await _printerProvider.load();
    if (_connectivity.lanAvailable) {
      _syncService.syncPending();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onSessionChanged);
    _foodOrderProvider.dispose();
    _userDirectoryProvider.dispose();
    _storeSettingsProvider.dispose();
    _printerProvider.dispose();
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
        ChangeNotifierProvider<AppController>.value(value: _controller),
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
        ChangeNotifierProvider<PrinterProvider>.value(
          value: _printerProvider,
        ),
        ChangeNotifierProvider<ReportShellBridge>.value(
          value: _reportShellBridge,
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Iqbal Park',
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: _themeMode,
        home: _loggedIn
            ? AppShell(
                key: const ValueKey<String>('app-shell'),
                controller: _controller,
                onLoggedOut: () {
                  if (!mounted) return;
                  setState(() => _loggedIn = false);
                },
              )
            : LoginScreen(
                key: const ValueKey<String>('login'),
                onLogin: _handleLogin,
                isDarkMode: _controller.isDarkMode,
                onToggleTheme: _controller.toggleThemeMode,
              ),
      ),
    );
  }

  void _handleLogin(StaffUser user) {
    _controller.loginStaffUser(user);
  }
}

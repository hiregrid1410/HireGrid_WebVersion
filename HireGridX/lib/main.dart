import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/router/app_router.dart';
import 'core/security/screen_security_service.dart';
import 'core/network/realtime_service.dart';
import 'providers/app_providers.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize application-wide screenshot & screen recording protection
  final screenSecurity = ScreenSecurityService();
  await screenSecurity.enableSecureMode();
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.warmCream,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  runApp(
    const ProviderScope(
      child: HireGridXApp(),
    ),
  );
}

class HireGridXApp extends ConsumerStatefulWidget {
  const HireGridXApp({super.key});

  @override
  ConsumerState<HireGridXApp> createState() => _HireGridXAppState();
}

class _HireGridXAppState extends ConsumerState<HireGridXApp> with WidgetsBindingObserver {
  StreamSubscription<Map<String, dynamic>>? _updateSub;
  bool _isUpdateDialogOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateSub = ref.read(realtimeServiceProvider).onUpdateAvailable.listen((event) {
        _showUpdatePopup();
      });
    });
  }

  void _showUpdatePopup() {
    if (_isUpdateDialogOpen || !mounted) return;
    final navContext = appRouter.routerDelegate.navigatorKey.currentContext;
    if (navContext == null) return;

    _isUpdateDialogOpen = true;
    showDialog<void>(
      context: navContext,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(ctx).cardColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('New Update Available'),
        content: const Text(
          'New content or changes have been published. Tap Update to load the latest data.',
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryGreen,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref.read(realtimeServiceProvider).applyPendingUpdate();
            },
            child: const Text('Update'),
          ),
        ],
      ),
    ).whenComplete(() {
      _isUpdateDialogOpen = false;
    });
  }

  @override
  void dispose() {
    _updateSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(realtimeServiceProvider).syncOnResume();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Eagerly initialize RealtimeService to listen for live updates
    ref.watch(realtimeServiceProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'HireGridX',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      themeAnimationDuration: Duration.zero,
      routerConfig: appRouter,
    );
  }
}

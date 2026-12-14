import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tetche/core/app_theme.dart';
import 'package:tetche/providers/app_provider.dart';
import 'package:tetche/views/app_router.dart';

class TetcheApp extends StatefulWidget {
  const TetcheApp({super.key});

  @override
  State<TetcheApp> createState() => _TetcheAppState();
}

class _TetcheAppState extends State<TetcheApp> with WidgetsBindingObserver {
  late final AppRouter _router = AppRouter(AppProvider.read(context));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AppProvider.read(context).resumeNotifications();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: AppColors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    );
    return MaterialApp.router(
      title: 'tetche',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerDelegate: _router,
    );
  }
}

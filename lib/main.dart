import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:tetche/app.dart';
import 'package:tetche/controllers/app_controller.dart';
import 'package:tetche/providers/app_provider.dart';
import 'package:tetche/services/cache_service.dart';
import 'package:tetche/services/firebase_session.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const demo = kDebugMode && bool.fromEnvironment('TETCHE_DEMO');
  final controller = AppController(
    CacheService(),
    session: demo ? null : FirebaseSession(),
  );
  await controller.restore();
  runApp(AppProvider(controller: controller, child: const TetcheApp()));
}

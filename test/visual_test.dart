import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tetche/app.dart';
import 'package:tetche/controllers/app_controller.dart';
import 'package:tetche/models/app_state.dart';
import 'package:tetche/providers/app_provider.dart';
import 'package:tetche/services/cache_service.dart';

void main() {
  testWidgets('splash visual', (tester) async {
    final outfit = FontLoader('Outfit')
      ..addFont(rootBundle.load('assets/fonts/Outfit-Regular.ttf'));
    await outfit.load();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final controller = AppController(CacheService());
    await controller.restore();
    await tester.pumpWidget(
      AppProvider(controller: controller, child: const TetcheApp()),
    );
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/tetche-wordmark-dark-mode.png'),
        tester.element(find.byType(TetcheApp)),
      );
    });
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(TetcheApp),
      matchesGoldenFile('goldens/tetche-splash.png'),
    );
  });

  testWidgets('explore visual', (tester) async {
    final outfit = FontLoader('Outfit')
      ..addFont(rootBundle.load('assets/fonts/Outfit-Regular.ttf'));
    await outfit.load();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final controller = AppController(CacheService());
    await controller.restore();
    controller.go(AppScreen.explore);
    await tester.pumpWidget(
      AppProvider(controller: controller, child: const TetcheApp()),
    );
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/tetche-wordmark-light-accent.png'),
        tester.element(find.byType(TetcheApp)),
      );
    });
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(TetcheApp),
      matchesGoldenFile('goldens/tetche-explore.png'),
    );
  });
}

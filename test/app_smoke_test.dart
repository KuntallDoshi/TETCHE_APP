import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tetche/app.dart';
import 'package:tetche/controllers/app_controller.dart';
import 'package:tetche/models/app_state.dart';
import 'package:tetche/providers/app_provider.dart';
import 'package:tetche/services/cache_service.dart';

Future<AppController> buildController() async {
  SharedPreferences.setMockInitialValues({});
  final controller = AppController(CacheService());
  await controller.restore();
  return controller;
}

void main() {
  testWidgets('complete entry flow reaches Explore', (tester) async {
    final controller = await buildController();
    await tester.pumpWidget(
      AppProvider(controller: controller, child: const TetcheApp()),
    );

    expect(find.text('people around you, right now'), findsOneWidget);
    await tester.tap(find.text('tap to start'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();

    expect(controller.state.screen, AppScreen.about);
    expect(find.text("who's this?"), findsOneWidget);
  });

  testWidgets('privacy setting persists through the controller', (
    tester,
  ) async {
    final controller = await buildController();
    controller.go(AppScreen.visibility);
    await tester.pumpWidget(
      AppProvider(controller: controller, child: const TetcheApp()),
    );
    await tester.pumpAndSettle();
    expect(find.text('You’re visible nearby'), findsOneWidget);
    controller.toggleVisible();
    await tester.pump();
    expect(find.text('You’re invisible'), findsOneWidget);
  });
}

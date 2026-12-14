import 'package:flutter/widgets.dart';
import 'package:tetche/controllers/app_controller.dart';

class AppProvider extends InheritedNotifier<AppController> {
  const AppProvider({
    super.key,
    required AppController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppController watch(BuildContext context) {
    final provider = context.dependOnInheritedWidgetOfExactType<AppProvider>();
    assert(provider != null, 'AppProvider is missing above this widget.');
    return provider!.notifier!;
  }

  static AppController read(BuildContext context) {
    final element = context
        .getElementForInheritedWidgetOfExactType<AppProvider>();
    return (element!.widget as AppProvider).notifier!;
  }
}

import 'package:flutter/material.dart';
import 'package:tetche/controllers/app_controller.dart';
import 'package:tetche/core/app_theme.dart';
import 'package:tetche/models/app_state.dart';
import 'package:tetche/providers/app_provider.dart';
import 'package:tetche/views/screens/account_screens.dart';
import 'package:tetche/views/screens/explore_screens.dart';
import 'package:tetche/views/screens/live_social_screens.dart';
import 'package:tetche/views/screens/onboarding_screens.dart';
import 'package:tetche/views/screens/social_screens.dart';
import 'package:tetche/views/screens/start_auth_screens.dart';
import 'package:tetche/views/widgets/tetche_widgets.dart';

class AppRouter extends RouterDelegate<AppScreen>
    with ChangeNotifier, PopNavigatorRouterDelegateMixin<AppScreen> {
  AppRouter(this._controller) : _screen = _controller.state.screen {
    _controller.addListener(_syncScreen);
  }

  final AppController _controller;
  AppScreen _screen;

  @override
  final navigatorKey = GlobalKey<NavigatorState>();

  void _syncScreen() {
    final screen = _controller.state.screen;
    if (_screen == screen) return;
    _screen = screen;
    notifyListeners();
  }

  @override
  Future<void> setNewRoutePath(AppScreen configuration) async {
    _controller.go(configuration);
  }

  @override
  Future<bool> popRoute() async {
    if (await super.popRoute()) return true;
    final previous = switch (_screen) {
      AppScreen.phone => AppScreen.welcome,
      AppScreen.otp => AppScreen.phone,
      AppScreen.about => AppScreen.otp,
      AppScreen.selfie => AppScreen.about,
      AppScreen.photos => AppScreen.selfie,
      AppScreen.vibe => AppScreen.photos,
      AppScreen.location => AppScreen.vibe,
      AppScreen.profile || AppScreen.connected => AppScreen.explore,
      AppScreen.chat => AppScreen.chats,
      AppScreen.editProfile || AppScreen.visibility => AppScreen.me,
      AppScreen.requests ||
      AppScreen.chats ||
      AppScreen.me => AppScreen.explore,
      _ => null,
    };
    if (previous == null) return false;
    _controller.go(previous);
    return true;
  }

  @override
  void dispose() {
    _controller.removeListener(_syncScreen);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMainTab = _MainTabs.screens.containsKey(_screen);
    return Navigator(
      key: navigatorKey,
      onDidRemovePage: (_) {},
      pages: [
        MaterialPage<void>(
          key: isMainTab ? const ValueKey('main-tabs') : ValueKey(_screen),
          name: isMainTab
              ? '/app'
              : switch (_screen) {
                  AppScreen.splash => '/',
                  AppScreen.vibe => '/features',
                  AppScreen.editProfile => '/me/edit',
                  AppScreen.visibility => '/me/visibility',
                  _ => '/${_screen.name}',
                },
          child: switch (_screen) {
            AppScreen.splash => const SplashScreen(),
            AppScreen.welcome => const WelcomeScreen(),
            AppScreen.phone => const PhoneScreen(),
            AppScreen.otp => const OtpScreen(),
            AppScreen.about => const AboutScreen(),
            AppScreen.selfie => const SelfieScreen(),
            AppScreen.photos => const PhotosScreen(),
            AppScreen.vibe => const FeaturesScreen(),
            AppScreen.location => const LocationScreen(),
            AppScreen.explore ||
            AppScreen.requests ||
            AppScreen.chats ||
            AppScreen.me => _MainTabs(active: _screen),
            AppScreen.profile =>
              _controller.isLive
                  ? const LivePersonScreen()
                  : const ProfileScreen(),
            AppScreen.connected => const ConnectedScreen(),
            AppScreen.chat =>
              _controller.isLive ? const LiveChatScreen() : const ChatScreen(),
            AppScreen.editProfile => const AboutScreen(editing: true),
            AppScreen.visibility => const VisibilityScreen(),
          },
        ),
      ],
    );
  }
}

class _MainTabs extends StatefulWidget {
  const _MainTabs({required this.active});

  static const screens = <AppScreen, Widget>{
    AppScreen.explore: ExploreScreen(),
    AppScreen.requests: RequestsScreen(),
    AppScreen.chats: ChatsScreen(),
    AppScreen.me: MeScreen(),
  };

  final AppScreen active;

  @override
  State<_MainTabs> createState() => _MainTabsState();
}

class _MainTabsState extends State<_MainTabs>
    with SingleTickerProviderStateMixin {
  late final _transition = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 160),
    value: 1,
  );
  late final _opacity = _transition
      .drive(CurveTween(curve: Curves.easeOutCubic))
      .drive(Tween(begin: .72, end: 1.0));

  @override
  void didUpdateWidget(covariant _MainTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _transition.value = 1;
      } else {
        _transition.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _transition.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final live = AppProvider.read(context).isLive;
    final active = widget.active;
    final screens = _MainTabs.screens;
    return Scaffold(
      backgroundColor: AppColors.white,
      body: FadeTransition(
        opacity: _opacity,
        child: IndexedStack(
          index: screens.keys.toList().indexOf(active),
          sizing: StackFit.expand,
          children: [
            for (final tab in screens.entries)
              TickerMode(
                enabled: tab.key == active,
                child: ExcludeFocus(
                  excluding: tab.key != active,
                  child: PrimaryScrollController.none(
                    child: !live
                        ? tab.value
                        : switch (tab.key) {
                            AppScreen.requests => const LiveRequestsScreen(),
                            AppScreen.chats => const LiveChatsScreen(),
                            _ => tab.value,
                          },
                  ),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: MainNav(active: active),
    );
  }
}

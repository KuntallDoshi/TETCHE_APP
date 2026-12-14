import 'dart:async';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:tetche/services/tetche_api.dart';

class DeviceNotifications {
  DeviceNotifications(this._api, this.onMessage);
  final TetcheApi _api;
  final void Function() onMessage;
  StreamSubscription<String>? _refresh;
  StreamSubscription<RemoteMessage>? _foreground;
  StreamSubscription<RemoteMessage>? _opened;
  Future<void>? _syncing;
  String? _registered;
  bool _stopping = false;

  Future<void> start({bool prompt = false}) {
    if (_stopping) return Future.value();
    final pending = _syncing;
    if (pending != null) {
      return prompt ? pending.then((_) => start(prompt: true)) : pending;
    }
    final operation = _start(prompt).whenComplete(() => _syncing = null);
    return _syncing = operation;
  }

  Future<void> _start(bool prompt) async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    final messaging = FirebaseMessaging.instance;
    final settings = prompt
        ? await messaging.requestPermission()
        : await messaging.getNotificationSettings();
    if (settings.authorizationStatus != AuthorizationStatus.authorized &&
        settings.authorizationStatus != AuthorizationStatus.provisional) {
      if (prompt) {
        throw const TetcheApiException(
          'Allow notifications in device settings.',
        );
      }
      return;
    }
    _refresh ??= messaging.onTokenRefresh.listen((_) {
      unawaited(start().catchError((Object _) {}));
    });
    _foreground ??= FirebaseMessaging.onMessage.listen((_) => onMessage());
    _opened ??= FirebaseMessaging.onMessageOpenedApp.listen((_) => onMessage());
    if (await messaging.getInitialMessage() != null) onMessage();
    if (Platform.isIOS && await messaging.getAPNSToken() == null) {
      if (prompt) {
        throw const TetcheApiException(
          'Your push token isn’t ready. Try again in a moment.',
        );
      }
      return;
    }
    await messaging.setAutoInitEnabled(true);
    final token = await messaging.getToken();
    if (token == null) {
      if (prompt) {
        throw const TetcheApiException('Could not register for notifications.');
      }
      return;
    }
    if (token == _registered) return;
    await _api.request(
      'PUT',
      '/v1/me/devices',
      body: {'token': token, 'platform': Platform.isIOS ? 'ios' : 'android'},
    );
    final previous = _registered;
    _registered = token;
    if (previous != null) await _remove(previous);
  }

  Future<void> stop() async {
    _stopping = true;
    try {
      await _syncing?.catchError((Object _) {});
      await _refresh?.cancel();
      await _foreground?.cancel();
      await _opened?.cancel();
      _refresh = null;
      _foreground = null;
      _opened = null;
      final token = _registered;
      _registered = null;
      if (token != null) await _remove(token);
      try {
        final messaging = FirebaseMessaging.instance;
        await messaging.setAutoInitEnabled(false);
        await messaging.deleteToken();
      } on Exception {
        // The server registration has already been removed when reachable.
      }
    } finally {
      _stopping = false;
    }
  }

  Future<void> _remove(String token) async {
    try {
      await _api.request(
        'DELETE',
        '/v1/me/devices/${Uri.encodeComponent(token)}',
      );
    } on TetcheApiException {
      // Rotation and sign-out still need to proceed when offline.
    }
  }
}

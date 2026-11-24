// Push (FCM) behind an interface (F11 UC-11-01). The default is [NoopPushService]: tests, web and any build
// without Firebase config never touch the SDK. Build with `--dart-define=FCM_ENABLED=true` (and the platform
// config file, never committed) to use [FcmPushService]; if Firebase cannot initialise it degrades to a no-op.
import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

const fcmEnabled = bool.fromEnvironment('FCM_ENABLED');

/// What a push carries for navigation (F11 §6.2 FCM `data`): `{notification_id, type, route}`.
class PushMessage {
  const PushMessage({this.notificationId, this.type, this.route, this.title, this.body});
  final String? notificationId, type, route, title, body;

  factory PushMessage.fromData(Map<String, dynamic> data, {String? title, String? body}) => PushMessage(
    notificationId: data['notification_id'] as String?,
    type: data['type'] as String?,
    route: data['route'] as String?,
    title: title,
    body: body,
  );
}

abstract class PushService {
  /// Starts the SDK. Never throws; [available] says whether push can work on this build.
  Future<void> init();
  bool get available;

  /// OS permission dialog (Android 13+ `POST_NOTIFICATIONS`, iOS alert/badge/sound). Call it after onboarding
  /// or the first registration, never at launch (UC-11-01 A4). Returns whether it was granted.
  Future<bool> requestPermission();

  /// Current device token, or null (no permission / unavailable).
  Future<String?> token();
  Stream<String> get onTokenRefresh;

  /// A push the user tapped while the app was in the background.
  Stream<PushMessage> get onOpened;

  /// The push that launched the app from a terminated state, once.
  Future<PushMessage?> initialMessage();

  /// Push received in the foreground (the app shows an in-app banner instead of an OS notification).
  Stream<PushMessage> get onForeground;
}

class NoopPushService implements PushService {
  const NoopPushService();
  @override
  Future<void> init() async {}
  @override
  bool get available => false;
  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<String?> token() async => null;
  @override
  Stream<String> get onTokenRefresh => const Stream.empty();
  @override
  Stream<PushMessage> get onOpened => const Stream.empty();
  @override
  Future<PushMessage?> initialMessage() async => null;
  @override
  Stream<PushMessage> get onForeground => const Stream.empty();
}

class FcmPushService implements PushService {
  bool _ok = false;

  @override
  bool get available => _ok;

  @override
  Future<void> init() async {
    try {
      await Firebase.initializeApp();
      _ok = true;
    } catch (e) {
      // No google-services.json / GoogleService-Info.plist in this build.
      debugPrint('FCM disabled: Firebase did not initialise ($e)');
      _ok = false;
    }
  }

  FirebaseMessaging get _fm => FirebaseMessaging.instance;

  @override
  Future<bool> requestPermission() async {
    if (!_ok) return false;
    try {
      final s = await _fm.requestPermission(alert: true, badge: true, sound: true);
      return s.authorizationStatus == AuthorizationStatus.authorized || s.authorizationStatus == AuthorizationStatus.provisional;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String?> token() async {
    if (!_ok) return null;
    try {
      // The registration token is what FCM HTTP v1 `message.token` expects; the replacement
      // (register/onRegistered) yields a Firebase Installation ID, a different direct-send target.
      // ignore: deprecated_member_use
      return await _fm.getToken();
    } catch (_) {
      return null;
    }
  }

  @override
  // ignore: deprecated_member_use (see token())
  Stream<String> get onTokenRefresh => _ok ? _fm.onTokenRefresh : const Stream.empty();

  static PushMessage _msg(RemoteMessage m) => PushMessage.fromData(Map<String, dynamic>.from(m.data), title: m.notification?.title, body: m.notification?.body);

  @override
  Stream<PushMessage> get onOpened => _ok ? FirebaseMessaging.onMessageOpenedApp.map(_msg) : const Stream.empty();

  @override
  Future<PushMessage?> initialMessage() async {
    if (!_ok) return null;
    final m = await _fm.getInitialMessage();
    return m == null ? null : _msg(m);
  }

  @override
  Stream<PushMessage> get onForeground => _ok ? FirebaseMessaging.onMessage.map(_msg) : const Stream.empty();
}

PushService buildPushService() => fcmEnabled ? FcmPushService() : const NoopPushService();

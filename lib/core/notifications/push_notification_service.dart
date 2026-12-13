import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import '../api/api_client.dart';
import 'push_notification_router.dart';

/// Shown by the OS automatically for background/terminated "notification"
/// payload messages; nothing else is needed here, but the handler must
/// exist and be a top-level/static function for the plugin to invoke it.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {}

/// Lets a foreground message show a banner without a BuildContext.
final GlobalKey<ScaffoldMessengerState> rootScaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Mirrors MAUI's FcmTokenService + FirebaseNotificationService: registers
/// this device's FCM token with the backend's /device-tokens endpoint,
/// shows foreground notifications, and routes a tapped notification to the
/// matching screen via PushNotificationRouter.
class PushNotificationService {
  PushNotificationService._();
  static final PushNotificationService instance = PushNotificationService._();

  ApiClient? _api;
  String? _lastToken;
  bool _listening = false;

  void attachApiClient(ApiClient api) => _api = api;

  Future<void> initListeners() async {
    if (_listening) return;
    _listening = true;
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    try {
      await FirebaseMessaging.instance.requestPermission(alert: true, badge: true, sound: true);
    } catch (_) {
      // Permission prompt failing must not block app startup.
    }
    FirebaseMessaging.onMessage.listen(_handleForeground);
    FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);
    FirebaseMessaging.instance.onTokenRefresh.listen(_registerWithToken);
    try {
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) _handleTap(initial);
    } catch (_) {}
  }

  void _handleForeground(RemoteMessage message) {
    final title = message.notification?.title ?? '';
    final body = message.notification?.body ?? '';
    if (title.isEmpty && body.isEmpty) return;
    final text = title.isEmpty ? body : (body.isEmpty ? title : '$title: $body');
    rootScaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 4)),
    );
    // Also nudge any already-open screen to reload, so an interest
    // accept/reject on Web shows up on mobile without a manual refresh.
    // A unique suffix is required: ValueNotifier only notifies listeners when
    // its value actually changes, so two consecutive pushes of the same type
    // (e.g. two "InterestAccepted" in a row) would otherwise silently not fire.
    final type = message.data['type']?.toString();
    if (type != null) {
      PushNotificationRouter.foregroundRefresh.value = '$type|${DateTime.now().microsecondsSinceEpoch}';
    }
  }

  void _handleTap(RemoteMessage message) {
    final type = message.data['type']?.toString();
    final notificationId = message.data['notificationId']?.toString();
    PushNotificationRouter.pending.value = PendingNotificationTap(type, notificationId);
  }

  Future<void> registerToken() async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;
      await _registerWithToken(token);
    } catch (_) {
      // Push notifications are best-effort; sign-in must not fail if this does.
    }
  }

  Future<void> _registerWithToken(String token) async {
    final api = _api;
    if (api == null) return;
    _lastToken = token;
    try {
      await api.post('/device-tokens', body: {'token': token, 'platform': 'android'}, authenticated: true);
    } catch (_) {}
  }

  Future<void> unregisterToken() async {
    final api = _api;
    if (api == null) return;
    final token = _lastToken;
    if (token == null || token.isEmpty) return;
    try {
      await api.delete('/device-tokens', body: {'token': token, 'platform': 'android'}, authenticated: true);
    } catch (_) {}
    _lastToken = null;
  }
}

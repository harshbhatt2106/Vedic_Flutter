import 'package:flutter/foundation.dart';

/// A tapped push notification's payload, waiting for a screen to act on it.
class PendingNotificationTap {
  const PendingNotificationTap(this.type, this.notificationId);
  final String? type;
  final String? notificationId;
}

/// Bridges a tapped push notification to whichever screen is listening —
/// mirrors MAUI's FirebaseNotificationService.NavigateForType routing,
/// without depending on named routes.
class PushNotificationRouter {
  PushNotificationRouter._();
  static final ValueNotifier<PendingNotificationTap?> pending = ValueNotifier(null);

  /// Fires on every foreground push, tapped or not - lets an already-open
  /// screen (e.g. Interests, Discover) reload itself the instant the other
  /// side accepts/rejects, instead of the member having to pull-to-refresh.
  static final ValueNotifier<String?> foregroundRefresh = ValueNotifier(null);
}

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'app/vedic_vivah_app.dart';
import 'core/notifications/push_notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
    await PushNotificationService.instance.initListeners();
  } catch (_) {
    // Push notifications are best-effort; the app must still start without
    // Firebase (e.g. no Google Play Services on the device).
  }
  runApp(const VedicVivahApp());
}

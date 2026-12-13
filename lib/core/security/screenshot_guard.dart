import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../notifications/push_notification_service.dart';

/// iOS has no API to block the system screenshot itself (unlike Android's
/// FLAG_SECURE, set natively in MainActivity.kt) - the native side can only
/// report that one was taken, via the 'vedicvivah/screenshot' channel set up
/// in AppDelegate.swift. This just surfaces that as a warning to the user.
class ScreenshotGuard {
  ScreenshotGuard._();
  static final ScreenshotGuard instance = ScreenshotGuard._();

  static const MethodChannel _channel = MethodChannel('vedicvivah/screenshot');

  void init() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'screenshotTaken') {
        rootScaffoldMessengerKey.currentState?.showSnackBar(
          const SnackBar(
            content: Text('This app may contain private member details - please avoid sharing screenshots.'),
            duration: Duration(seconds: 4),
          ),
        );
      }
    });
  }
}

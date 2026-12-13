import Flutter
import UIKit

// iOS gives apps no API to block the system screenshot itself (unlike Android's
// FLAG_SECURE) - only two things are achievable: hide the app-switcher snapshot
// of private content (blurred here while backgrounded) and notify Flutter when a
// screenshot was taken, so the UI can warn the user after the fact.
@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var privacyBlurView: UIVisualEffectView?
  private var screenshotChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    NotificationCenter.default.addObserver(
      self, selector: #selector(applyPrivacyBlur),
      name: UIApplication.willResignActiveNotification, object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(removePrivacyBlur),
      name: UIApplication.didBecomeActiveNotification, object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(handleScreenshot),
      name: UIApplication.userDidTakeScreenshotNotification, object: nil)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let controller = window?.rootViewController as? FlutterViewController {
      screenshotChannel = FlutterMethodChannel(
        name: "vedicvivah/screenshot", binaryMessenger: controller.binaryMessenger)
    }
  }

  @objc private func applyPrivacyBlur() {
    guard let window = window, privacyBlurView == nil else { return }
    let blur = UIVisualEffectView(effect: UIBlurEffect(style: .regular))
    blur.frame = window.bounds
    blur.tag = 0xBEEF
    window.addSubview(blur)
    privacyBlurView = blur
  }

  @objc private func removePrivacyBlur() {
    privacyBlurView?.removeFromSuperview()
    privacyBlurView = nil
  }

  @objc private func handleScreenshot() {
    screenshotChannel?.invokeMethod("screenshotTaken", arguments: nil)
  }
}

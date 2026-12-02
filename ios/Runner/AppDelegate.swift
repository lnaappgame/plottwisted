import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Rappels (flutter_local_notifications, README) : affichage et toucher des notifications,
    // aussi quand le jeu est ouvert (même réglage que Méninges, Faisceau et le Clos). Posé avant
    // super.application, donc avant GeneratedPluginRegistrant (didInitializeImplicitFlutterEngine).
    // iOS 15 minimum : pas de test #available(iOS 10.0, *).
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}

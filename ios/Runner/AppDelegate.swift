import UIKit
import Flutter
import flutter_local_notifications
import workmanager


@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Set the plugin registrant callback for local notifications
    FlutterLocalNotificationsPlugin.setPluginRegistrantCallback { (registry) in
        GeneratedPluginRegistrant.register(with: registry)
    }

    // Set the notification center delegate for iOS 10 and above
    if #available(iOS 10.0, *) {
        UNUserNotificationCenter.current().delegate = self
    }

    // Clear existing notifications if it's the first app launch
    let isFirstLaunch = !UserDefaults.standard.bool(forKey: "Notification")
    if isFirstLaunch {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        UserDefaults.standard.set(true, forKey: "Notification")
    }

    // Register plugins
    GeneratedPluginRegistrant.register(with: self)
    WorkmanagerPlugin.registerTask(withIdentifier: "fetchAndNotifyPhrase")
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}

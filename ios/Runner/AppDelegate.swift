import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var launchOptions: [UIApplication.LaunchOptionsKey: Any]?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    self.launchOptions = launchOptions
    // Plugins register after launch with the implicit engine, so
    // firebase_messaging misses didFinishLaunching, where it would normally
    // do this. Without it no APNs token arrives and FCM can't issue one.
    application.registerForRemoteNotifications()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    let registry = engineBridge.pluginRegistry
    GeneratedPluginRegistrant.register(with: registry)
    finishFirebaseMessagingSetup(registry)
  }

  /// firebase_messaging does its iOS setup when it hears
  /// UIApplicationDidFinishLaunchingNotification: it becomes the notification
  /// center delegate (needed for foreground banners and onMessage), hooks the
  /// app delegate (needed for taps) and records the push that launched the
  /// app. With the implicit engine it registers after that notification has
  /// already fired, so hand it the launch event directly.
  private func finishFirebaseMessagingSetup(_ registry: FlutterPluginRegistry) {
    let selector = NSSelectorFromString("application_onDidFinishLaunchingNotification:")
    guard
      let plugin = registry.valuePublished(byPlugin: "FLTFirebaseMessagingPlugin") as? NSObject,
      plugin.responds(to: selector)
    else { return }
    let userInfo = launchOptions.map { Dictionary(uniqueKeysWithValues: $0.map { ($0.key.rawValue, $0.value) }) }
    let launch = Notification(
      name: UIApplication.didFinishLaunchingNotification,
      object: UIApplication.shared,
      userInfo: userInfo
    )
    plugin.perform(selector, with: launch)
  }
}

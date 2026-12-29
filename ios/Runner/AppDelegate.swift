import AVFoundation
import Flutter
import UIKit
import UserNotifications
import flutter_local_notifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var platformHandler: WirdPlatformHandler?
  private var compassHandler: CompassStreamHandler?
  private var compassEventChannel: FlutterEventChannel?
  private var compassControlChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    configureAudioSession()
    application.beginReceivingRemoteControlEvents()
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate

    if let shortcutItem = launchOptions?[.shortcutItem] as? UIApplicationShortcutItem {
      WirdShortcutRouter.storeColdStartShortcut(shortcutItem)
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    FlutterLocalNotificationsPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let messenger = engineBridge.applicationRegistrar.messenger()
    platformHandler = WirdPlatformHandler(messenger: messenger)

    let compass = CompassStreamHandler()
    compassHandler = compass

    let eventChannel = FlutterEventChannel(
      name: "com.wird.wird/compass",
      binaryMessenger: messenger
    )
    eventChannel.setStreamHandler(compass)
    compassEventChannel = eventChannel

    let controlChannel = FlutterMethodChannel(
      name: "com.wird.wird/compass_control",
      binaryMessenger: messenger
    )
    controlChannel.setMethodCallHandler { [weak compass] call, result in
      guard let compass = compass else {
        result(FlutterError(code: "unavailable", message: "Compass handler released", details: nil))
        return
      }
      let args = call.arguments as? [String: Any]
      switch call.method {
      case "checkAvailability":
        result(compass.checkAvailability())
      case "setLocation":
        let lat = (args?["latitude"] as? NSNumber)?.doubleValue ?? 36.7538
        let lng = (args?["longitude"] as? NSNumber)?.doubleValue ?? 3.0588
        compass.setLocation(latitude: lat, longitude: lng)
        result(nil)
      case "getDeclination":
        let lat = (args?["latitude"] as? NSNumber)?.doubleValue ?? 36.7538
        let lng = (args?["longitude"] as? NSNumber)?.doubleValue ?? 3.0588
        result(compass.getGeomagneticInfo(latitude: lat, longitude: lng))
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    compassControlChannel = controlChannel
  }

  override func application(
    _ application: UIApplication,
    performActionFor shortcutItem: UIApplicationShortcutItem,
    completionHandler: @escaping (Bool) -> Void
  ) {
    completionHandler(WirdShortcutRouter.handleShortcut(shortcutItem))
  }

  private func configureAudioSession() {
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(
        .playback,
        mode: .default,
        options: [.allowAirPlay, .allowBluetoothA2DP]
      )
      try session.setActive(true)
    } catch {
      // Non-fatal: audio_session plugin will re-configure on playback start.
    }
  }
}

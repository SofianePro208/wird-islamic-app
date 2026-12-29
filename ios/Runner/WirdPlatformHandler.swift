import AVFoundation
import Flutter
import Photos
import UIKit

/// Stores pending quick-action routes across cold/warm iOS scene launches.
enum WirdShortcutRouter {
  private static var pendingRoute: String?
  static var onLiveRoute: ((String) -> Void)?

  static func mapShortcutType(_ type: String) -> String? {
    switch type {
    case "com.wird.wird.shortcut.quran":
      return "/quran"
    case "com.wird.wird.shortcut.adhkar":
      return "/adhkar"
    case "com.wird.wird.shortcut.qibla":
      return "/qibla"
    case "com.wird.wird.shortcut.tasbih":
      return "/tasbih"
    default:
      return nil
    }
  }

  @discardableResult
  static func handleShortcut(_ item: UIApplicationShortcutItem) -> Bool {
    guard let route = mapShortcutType(item.type) else { return false }
    if let live = onLiveRoute {
      DispatchQueue.main.async {
        live(route)
      }
    } else {
      pendingRoute = route
    }
    return true
  }

  static func storeColdStartShortcut(_ item: UIApplicationShortcutItem) {
    if let route = mapShortcutType(item.type) {
      pendingRoute = route
    }
  }

  static func takePendingRoute() -> String? {
    defer { pendingRoute = nil }
    return pendingRoute
  }
}

/// Native iOS MethodChannel handler implementing cross-platform utilities on
/// `com.wird.wird/platform` (Adhan `.caf` preview, gallery save, keep-screen-on,
/// Apple Maps nearby mosques, Arabic `AVSpeechSynthesizer`, and quick actions).
final class WirdPlatformHandler: NSObject, AVSpeechSynthesizerDelegate {
  private let channel: FlutterMethodChannel
  private var audioPlayer: AVAudioPlayer?
  private let speechSynthesizer = AVSpeechSynthesizer()

  init(messenger: FlutterBinaryMessenger) {
    self.channel = FlutterMethodChannel(name: "com.wird.wird/platform", binaryMessenger: messenger)
    super.init()
    speechSynthesizer.delegate = self
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
    WirdShortcutRouter.onLiveRoute = { [weak self] route in
      self?.emitOpenRoute(route)
    }
  }

  deinit {
    stopAdhanPreview()
    speechSynthesizer.stopSpeaking(at: .immediate)
    WirdShortcutRouter.onLiveRoute = nil
  }

  func emitOpenRoute(_ route: String) {
    guard route.hasPrefix("/") else { return }
    DispatchQueue.main.async { [weak self] in
      self?.channel.invokeMethod("onOpenRoute", arguments: route)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "takeLaunchRoute":
      result(WirdShortcutRouter.takePendingRoute())

    case "playAdhanPreview":
      let resource = (args?["resource"] as? String) ?? ""
      result(playAdhanPreview(resourceName: resource))

    case "stopAdhanPreview":
      stopAdhanPreview()
      result(nil)

    case "setKeepScreenOn":
      let enabled = (args?["enabled"] as? Bool) ?? false
      DispatchQueue.main.async {
        UIApplication.shared.isIdleTimerDisabled = enabled
      }
      result(nil)

    case "saveImageToGallery":
      guard let typedData = args?["bytes"] as? FlutterStandardTypedData else {
        result(false)
        return
      }
      saveImageToGallery(data: typedData.data, result: result)

    case "openNotificationSettings":
      openNotificationSettings(result: result)

    case "openAppDetailsSettings":
      openAppSettings(result: result)

    case "openNearbyMosques":
      let lat = (args?["latitude"] as? NSNumber)?.doubleValue ?? 36.7538
      let lng = (args?["longitude"] as? NSNumber)?.doubleValue ?? 3.0588
      openNearbyMosques(latitude: lat, longitude: lng, result: result)

    case "isArabicTtsAvailable":
      let available = AVSpeechSynthesisVoice.speechVoices().contains {
        $0.language.lowercased().hasPrefix("ar")
      }
      result(available)

    case "speakArabic":
      let text = (args?["text"] as? String) ?? ""
      let rate = (args?["rate"] as? NSNumber)?.doubleValue ?? 0.9
      result(speakArabic(text: text, flutterRate: rate))

    case "stopArabicTts":
      speechSynthesizer.stopSpeaking(at: .immediate)
      result(nil)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func playAdhanPreview(resourceName: String) -> Bool {
    stopAdhanPreview()
    guard !resourceName.isEmpty else { return false }
    guard let url = Bundle.main.url(forResource: resourceName, withExtension: "caf") else {
      return false
    }
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.playback, mode: .default, options: [.allowAirPlay, .allowBluetoothA2DP])
      try session.setActive(true)
      let player = try AVAudioPlayer(contentsOf: url)
      player.prepareToPlay()
      audioPlayer = player
      return player.play()
    } catch {
      audioPlayer = nil
      return false
    }
  }

  private func stopAdhanPreview() {
    audioPlayer?.stop()
    audioPlayer = nil
  }

  private func saveImageToGallery(data: Data, result: @escaping FlutterResult) {
    guard let image = UIImage(data: data) else {
      result(false)
      return
    }
    PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
      guard status == .authorized || status == .limited else {
        DispatchQueue.main.async { result(false) }
        return
      }
      PHPhotoLibrary.shared().performChanges({
        PHAssetChangeRequest.creationRequestForAsset(from: image)
      }) { success, _ in
        DispatchQueue.main.async { result(success) }
      }
    }
  }

  private func openNotificationSettings(result: @escaping FlutterResult) {
    let urlString: String
    if #available(iOS 16.0, *) {
      urlString = UIApplication.openNotificationSettingsURLString
    } else {
      urlString = UIApplication.openSettingsURLString
    }
    openUrl(urlString, result: result)
  }

  private func openAppSettings(result: @escaping FlutterResult) {
    openUrl(UIApplication.openSettingsURLString, result: result)
  }

  private func openNearbyMosques(latitude: Double, longitude: Double, result: @escaping FlutterResult) {
    let query = "مسجد".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "mosque"
    let mapsUrl = "maps://?q=\(query)&ll=\(latitude),\(longitude)"
    let fallbackUrl = "https://maps.apple.com/?q=\(query)&ll=\(latitude),\(longitude)"
    DispatchQueue.main.async {
      if let url = URL(string: mapsUrl), UIApplication.shared.canOpenURL(url) {
        UIApplication.shared.open(url, options: [:]) { ok in result(ok) }
      } else if let webUrl = URL(string: fallbackUrl) {
        UIApplication.shared.open(webUrl, options: [:]) { ok in result(ok) }
      } else {
        result(false)
      }
    }
  }

  private func openUrl(_ urlString: String, result: @escaping FlutterResult) {
    guard let url = URL(string: urlString) else {
      result(false)
      return
    }
    DispatchQueue.main.async {
      UIApplication.shared.open(url, options: [:]) { ok in result(ok) }
    }
  }

  private func speakArabic(text: String, flutterRate: Double) -> Bool {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return false }
    let voices = AVSpeechSynthesisVoice.speechVoices().filter {
      $0.language.lowercased().hasPrefix("ar")
    }
    guard let chosenVoice = voices.first(where: { $0.language == "ar-SA" }) ?? voices.first else {
      return false
    }
    if speechSynthesizer.isSpeaking {
      speechSynthesizer.stopSpeaking(at: .immediate)
    }
    let utterance = AVSpeechUtterance(string: trimmed)
    utterance.voice = chosenVoice
    let normalizedRate = Float(max(0.32, min(0.58, Double(AVSpeechUtteranceDefaultSpeechRate) * flutterRate)))
    utterance.rate = normalizedRate
    speechSynthesizer.speak(utterance)
    return true
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
    DispatchQueue.main.async { [weak self] in
      self?.channel.invokeMethod("onTtsComplete", arguments: nil)
    }
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
    DispatchQueue.main.async { [weak self] in
      self?.channel.invokeMethod("onTtsComplete", arguments: nil)
    }
  }
}

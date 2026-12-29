import CoreLocation
import Flutter
import Foundation

/// Native iOS compass handler backed by `CoreLocation` (`CLLocationManager`).
///
/// Mirrors Android's `NativeCompassStreamHandler.kt` on the exact same
/// `com.wird.wird/compass` EventChannel and `com.wird.wird/compass_control`
/// MethodChannel so Flutter Qibla code runs identically on both platforms.
final class CompassStreamHandler: NSObject, FlutterStreamHandler, CLLocationManagerDelegate {
  private let locationManager = CLLocationManager()
  private var eventSink: FlutterEventSink?
  private var lastDeclinationDeg: Double = 0.0
  private var lastEmitTime: TimeInterval = 0.0
  private var smoothedCos: Double?
  private var smoothedSin: Double?
  private var latitude: Double = 36.7538
  private var longitude: Double = 3.0588

  private let lowPassAlpha: Double = 0.25
  private let minEmitInterval: TimeInterval = 0.045

  override init() {
    super.init()
    locationManager.delegate = self
    locationManager.headingFilter = 0.5
  }

  deinit {
    stopHeading()
  }

  func checkAvailability() -> [String: Any] {
    if CLLocationManager.headingAvailable() {
      return [
        "status": "available",
        "sensorType": "core_location",
      ]
    }
    return [
      "status": "no_sensor",
      "sensorType": "none",
    ]
  }

  func setLocation(latitude: Double, longitude: Double) {
    self.latitude = max(-89.9999, min(89.9999, latitude))
    self.longitude = max(-180.0, min(180.0, longitude))
  }

  func getGeomagneticInfo(latitude: Double, longitude: Double) -> [String: Double] {
    setLocation(latitude: latitude, longitude: longitude)
    return [
      "declinationDegrees": lastDeclinationDeg,
      "expectedFieldUt": 45.0,
    ]
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    stopHeading()
    eventSink = events
    resetFilters()

    guard CLLocationManager.headingAvailable() else {
      return FlutterError(
        code: "no_sensor",
        message: "Compass heading sensor is unavailable on this device.",
        details: nil
      )
    }

    locationManager.startUpdatingHeading()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    stopHeading()
    eventSink = nil
    return nil
  }

  private func stopHeading() {
    locationManager.stopUpdatingHeading()
    resetFilters()
  }

  private func resetFilters() {
    smoothedCos = nil
    smoothedSin = nil
    lastEmitTime = 0.0
  }

  func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool {
    return true
  }

  func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
    guard let sink = eventSink else { return }

    let now = ProcessInfo.processInfo.systemUptime
    if now - lastEmitTime < minEmitInterval { return }

    let rawMag = newHeading.magneticHeading
    guard rawMag.isFinite, rawMag >= 0.0 else { return }

    let hasTrue = newHeading.trueHeading.isFinite && newHeading.trueHeading >= 0.0
    if hasTrue {
      lastDeclinationDeg = normalizeSigned180(newHeading.trueHeading - rawMag)
    }

    let rawTarget = hasTrue ? newHeading.trueHeading : rawMag
    guard let smoothedTarget = smoothCircular(rawTarget) else { return }
    let smoothedMag = hasTrue ? normalize360(smoothedTarget - lastDeclinationDeg) : smoothedTarget
    lastEmitTime = now

    let payload: [String: Any?] = [
      "magneticHeading": smoothedMag,
      "trueHeading": hasTrue ? smoothedTarget : normalize360(smoothedMag + lastDeclinationDeg),
      "declination": lastDeclinationDeg,
      "expectedFieldUt": 45.0,
      "fieldStrengthUt": nil,
      "accuracy": mapAccuracy(newHeading.headingAccuracy),
      "sensorType": "core_location",
    ]
    DispatchQueue.main.async {
      sink(payload)
    }
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    guard let sink = eventSink else { return }
    let nsError = error as NSError
    if nsError.domain == kCLErrorDomain && nsError.code == CLError.headingFailure.rawValue {
      let payload: [String: Any?] = [
        "magneticHeading": 0.0,
        "trueHeading": nil,
        "declination": lastDeclinationDeg,
        "expectedFieldUt": 45.0,
        "fieldStrengthUt": nil,
        "accuracy": "unreliable",
        "sensorType": "core_location",
      ]
      DispatchQueue.main.async {
        sink(payload)
      }
    }
  }

  private func smoothCircular(_ rawDeg: Double) -> Double? {
    let rad = rawDeg * .pi / 180.0
    let sampleCos = cos(rad)
    let sampleSin = sin(rad)
    guard let prevCos = smoothedCos, let prevSin = smoothedSin else {
      smoothedCos = sampleCos
      smoothedSin = sampleSin
      return normalize360(rawDeg)
    }
    let nextCos = prevCos + lowPassAlpha * (sampleCos - prevCos)
    let nextSin = prevSin + lowPassAlpha * (sampleSin - prevSin)
    let mag = sqrt(nextCos * nextCos + nextSin * nextSin)
    if mag < 1e-6 {
      smoothedCos = sampleCos
      smoothedSin = sampleSin
    } else {
      smoothedCos = nextCos / mag
      smoothedSin = nextSin / mag
    }
    guard let finalSin = smoothedSin, let finalCos = smoothedCos else { return nil }
    return normalize360(atan2(finalSin, finalCos) * 180.0 / .pi)
  }

  private func normalize360(_ degrees: Double) -> Double {
    let wrapped = degrees.truncatingRemainder(dividingBy: 360.0)
    if wrapped == 0.0 { return 0.0 }
    return wrapped < 0.0 ? wrapped + 360.0 : wrapped
  }

  private func normalizeSigned180(_ degrees: Double) -> Double {
    var d = degrees.truncatingRemainder(dividingBy: 360.0)
    if d > 180.0 { d -= 360.0 }
    if d < -180.0 { d += 360.0 }
    return d
  }

  private func mapAccuracy(_ degrees: CLLocationDirection) -> String {
    if degrees < 0.0 { return "unreliable" }
    if degrees <= 10.0 { return "high" }
    if degrees <= 25.0 { return "medium" }
    if degrees <= 45.0 { return "low" }
    return "unreliable"
  }
}

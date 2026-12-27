import 'package:flutter/foundation.dart';

/// Availability status of magnetometer / orientation sensors on the device.
enum QiblaSensorAvailability {
  available,
  noSensor,
  permissionRequired,
  permissionDenied,
  unsupported,
}

/// Normalized sensor accuracy reported by the platform compass.
enum QiblaCalibrationLevel {
  unknown,
  unreliable,
  low,
  medium,
  high;

  bool get needsCalibration =>
      this == QiblaCalibrationLevel.unreliable ||
      this == QiblaCalibrationLevel.low;

  String get labelAr => switch (this) {
    QiblaCalibrationLevel.high => 'دقة عالية',
    QiblaCalibrationLevel.medium => 'دقة متوسطة',
    QiblaCalibrationLevel.low => 'دقة منخفضة — يُنصح بالمعايرة',
    QiblaCalibrationLevel.unreliable => 'المعايرة مطلوبة',
    QiblaCalibrationLevel.unknown => 'جاري تقييم الدقة',
  };
}

/// Computed geometric and geomagnetic reference data for a location relative
/// to the Kaaba in Makkah.
@immutable
final class QiblaInfo {
  const QiblaInfo({
    required this.latitude,
    required this.longitude,
    required this.bearingTrueDegrees,
    required this.distanceKm,
    required this.declinationDegrees,
    required this.expectedFieldUt,
    required this.isDeclinationModelValid,
  });

  /// Location latitude in decimal degrees.
  final double latitude;

  /// Location longitude in decimal degrees.
  final double longitude;

  /// Clockwise angle from **True North** to the Kaaba, in `[0, 360)`.
  final double bearingTrueDegrees;

  /// Great-circle distance to the Kaaba in kilometers.
  final double distanceKm;

  /// Local magnetic declination from NOAA WMM2025 (positive = East).
  /// `trueHeading = normalize360(magneticHeading + declinationDegrees)`.
  final double declinationDegrees;

  /// Expected local Earth geomagnetic field intensity in microtesla (µT).
  final double expectedFieldUt;

  /// Whether the evaluation timestamp lies inside the WMM2025 validity window
  /// (2025.0–2030.0).
  final bool isDeclinationModelValid;

  /// Approximate bearing relative to **Magnetic North**, in `[0, 360)`.
  double get bearingMagneticDegrees {
    final raw = bearingTrueDegrees - declinationDegrees;
    final wrapped = raw % 360.0;
    return wrapped < 0 ? wrapped + 360.0 : wrapped;
  }

  /// Distance formatted to integer km for clean Arabic UI readouts.
  int get distanceKmRounded => distanceKm.round();
}

/// Raw reading emitted by [QiblaSensorSource] before vector smoothing.
@immutable
final class QiblaSensorReading {
  const QiblaSensorReading({
    required this.magneticHeadingDegrees,
    this.trueHeadingDegrees,
    this.calibration = QiblaCalibrationLevel.unknown,
    this.errorDegrees,
    this.declinationDegrees,
    this.expectedFieldUt,
  });

  /// Device heading relative to Magnetic North, in `[0, 360)`.
  final double magneticHeadingDegrees;

  /// Optional platform/GeomagneticField-corrected heading relative to True North.
  final double? trueHeadingDegrees;

  /// Current platform calibration quality.
  final QiblaCalibrationLevel calibration;

  /// Optional estimated deviation error in degrees.
  final double? errorDegrees;

  /// Optional live magnetic declination (degrees, East positive).
  final double? declinationDegrees;

  /// Optional expected local Earth geomagnetic field intensity (µT).
  final double? expectedFieldUt;
}

/// Combined immutable UI state driving the live Qibla compass and fallbacks.
@immutable
final class QiblaCompassState {
  const QiblaCompassState({
    required this.info,
    this.availability = QiblaSensorAvailability.available,
    this.isCheckingSensor = true,
    this.isListening = false,
    this.smoothedHeadingTrueDegrees,
    this.rawMagneticHeadingDegrees,
    this.calibration = QiblaCalibrationLevel.unknown,
    this.fieldStrengthUt,
    this.isMagneticInterference = false,
    this.isAligned = false,
    this.alignmentDeltaDegrees,
    this.sensorErrorMessage,
    this.hapticTriggerCount = 0,
  });

  /// Tolerance window in degrees (`±2°`) considered aligned with the Qibla.
  static const double alignmentToleranceDegrees = 2.0;

  final QiblaInfo info;
  final QiblaSensorAvailability availability;
  final bool isCheckingSensor;
  final bool isListening;
  final double? smoothedHeadingTrueDegrees;
  final double? rawMagneticHeadingDegrees;
  final QiblaCalibrationLevel calibration;
  final double? fieldStrengthUt;
  final bool isMagneticInterference;
  final bool isAligned;

  /// Signed shortest turn angle from current heading to Qibla (`[-180, 180]`).
  /// Positive = rotate clockwise (right); negative = rotate counter-clockwise (left).
  final double? alignmentDeltaDegrees;
  final String? sensorErrorMessage;

  /// Incremented strictly on entering alignment (with hysteresis) so the UI
  /// fires haptic feedback once per lock-on instead of vibrating continuously.
  final int hapticTriggerCount;

  bool get hasSensorFailure =>
      availability != QiblaSensorAvailability.available ||
      sensorErrorMessage != null;

  bool get needsCalibrationWarning =>
      !hasSensorFailure &&
      (calibration.needsCalibration || isMagneticInterference);

  QiblaCompassState copyWith({
    QiblaInfo? info,
    QiblaSensorAvailability? availability,
    bool? isCheckingSensor,
    bool? isListening,
    double? smoothedHeadingTrueDegrees,
    bool clearHeading = false,
    double? rawMagneticHeadingDegrees,
    QiblaCalibrationLevel? calibration,
    double? fieldStrengthUt,
    bool clearFieldStrength = false,
    bool? isMagneticInterference,
    bool? isAligned,
    double? alignmentDeltaDegrees,
    bool clearAlignmentDelta = false,
    String? sensorErrorMessage,
    bool clearError = false,
    int? hapticTriggerCount,
  }) {
    return QiblaCompassState(
      info: info ?? this.info,
      availability: availability ?? this.availability,
      isCheckingSensor: isCheckingSensor ?? this.isCheckingSensor,
      isListening: isListening ?? this.isListening,
      smoothedHeadingTrueDegrees: clearHeading
          ? null
          : (smoothedHeadingTrueDegrees ?? this.smoothedHeadingTrueDegrees),
      rawMagneticHeadingDegrees: clearHeading
          ? null
          : (rawMagneticHeadingDegrees ?? this.rawMagneticHeadingDegrees),
      calibration: calibration ?? this.calibration,
      fieldStrengthUt: clearFieldStrength
          ? null
          : (fieldStrengthUt ?? this.fieldStrengthUt),
      isMagneticInterference:
          isMagneticInterference ?? this.isMagneticInterference,
      isAligned: isAligned ?? this.isAligned,
      alignmentDeltaDegrees: clearAlignmentDelta
          ? null
          : (alignmentDeltaDegrees ?? this.alignmentDeltaDegrees),
      sensorErrorMessage: clearError
          ? null
          : (sensorErrorMessage ?? this.sensorErrorMessage),
      hapticTriggerCount: hapticTriggerCount ?? this.hapticTriggerCount,
    );
  }
}

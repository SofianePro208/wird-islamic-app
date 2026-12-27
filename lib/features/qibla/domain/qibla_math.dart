import 'dart:math' as math;

import 'package:adhan_dart/adhan_dart.dart';

import 'qibla_entities.dart';

/// Pure astronomical, geomagnetic, and vector-angle utilities for Qibla.
abstract final class QiblaMath {
  static const double _earthRadiusKm = 6371.0088;

  /// Normalizes any finite angle in degrees into `[0, 360)`.
  static double normalize360(double degrees) {
    final normalized = degrees % 360.0;
    if (normalized == 0.0) {
      return 0.0;
    }
    return normalized < 0.0 ? normalized + 360.0 : normalized;
  }

  /// Shortest signed angular delta from [fromDegrees] to [toDegrees] in `[-180, 180]`.
  ///
  /// Positive means rotate clockwise (right); negative means counter-clockwise (left).
  static double shortestSignedDelta(double fromDegrees, double toDegrees) {
    final diff = normalize360(toDegrees) - normalize360(fromDegrees);
    if (diff > 180.0) {
      return diff - 360.0;
    }
    if (diff < -180.0) {
      return diff + 360.0;
    }
    return diff;
  }

  /// Computes great-circle distance in kilometers between two WGS84 points
  /// using the Haversine formula.
  static double distanceKm({
    required double fromLatitude,
    required double fromLongitude,
    required double toLatitude,
    required double toLongitude,
  }) {
    final lat1 = _toRadians(fromLatitude);
    final lat2 = _toRadians(toLatitude);
    final dLat = _toRadians(toLatitude - fromLatitude);
    final dLng = _toRadians(toLongitude - fromLongitude);

    final sinHalfLat = math.sin(dLat / 2.0);
    final sinHalfLng = math.sin(dLng / 2.0);
    final a =
        sinHalfLat * sinHalfLat +
        math.cos(lat1) * math.cos(lat2) * sinHalfLng * sinHalfLng;
    final c = 2.0 * math.atan2(math.sqrt(a), math.sqrt(math.max(0.0, 1.0 - a)));
    return _earthRadiusKm * c;
  }

  /// Calculates full Qibla bearing and distance to the Kaaba offline.
  ///
  /// On Android runtime, live magnetic declination and expected Earth field
  /// intensity (µT) are supplied by native `android.hardware.GeomagneticField`.
  static QiblaInfo calculate({
    required double latitude,
    required double longitude,
    DateTime? date,
    double declinationDegrees = 0.0,
    double expectedFieldUt = 45.0,
    bool isDeclinationModelValid = true,
  }) {
    final safeLat = latitude.clamp(-89.9999, 89.9999);
    final safeLng = longitude.clamp(-180.0, 180.0);
    final bearing = normalize360(Qibla.qibla(Coordinates(safeLat, safeLng)));
    final distance = distanceKm(
      fromLatitude: safeLat,
      fromLongitude: safeLng,
      toLatitude: Qibla.makkah.latitude,
      toLongitude: Qibla.makkah.longitude,
    );

    return QiblaInfo(
      latitude: safeLat,
      longitude: safeLng,
      bearingTrueDegrees: bearing,
      distanceKm: distance,
      declinationDegrees: declinationDegrees.isFinite
          ? declinationDegrees
          : 0.0,
      expectedFieldUt: (expectedFieldUt.isFinite && expectedFieldUt > 0)
          ? expectedFieldUt
          : 45.0,
      isDeclinationModelValid: isDeclinationModelValid,
    );
  }

  /// Converts magnetic heading to true heading using [declinationDegrees]
  /// (`true = magnetic + declination`, positive East).
  static double magneticToTrueHeading({
    required double magneticHeadingDegrees,
    required double declinationDegrees,
  }) {
    return normalize360(magneticHeadingDegrees + declinationDegrees);
  }

  /// Arabic 8-point cardinal/intercardinal label for an angle in `[0, 360)`.
  static String cardinalLabelAr(double degrees) {
    final normalized = normalize360(degrees);
    final index = ((normalized + 22.5) ~/ 45.0) % 8;
    return switch (index) {
      0 => 'الشمال',
      1 => 'الشمال الشرقي',
      2 => 'الشرق',
      3 => 'الجنوب الشرقي',
      4 => 'الجنوب',
      5 => 'الجنوب الغربي',
      6 => 'الغرب',
      _ => 'الشمال الغربي',
    };
  }

  static double _toRadians(double degrees) => degrees * math.pi / 180.0;

  static double _toDegrees(double radians) => radians * 180.0 / math.pi;
}

/// Exponential low-pass filter operating in 2D unit-vector `(cos, sin)` space
/// so transitions across `359° <-> 0°` interpolate smoothly along the shortest
/// arc instead of spinning around `180°`.
final class CircularHeadingSmoother {
  CircularHeadingSmoother({this.alpha = 0.18})
    : assert(alpha > 0.0 && alpha <= 1.0, 'alpha must be in (0, 1]');

  /// Smoothing responsiveness factor (`0.18` balances calm motion and quick turn response).
  final double alpha;

  double? _cos;
  double? _sin;

  double? get current {
    final c = _cos;
    final s = _sin;
    if (c == null || s == null) {
      return null;
    }
    return QiblaMath.normalize360(QiblaMath._toDegrees(math.atan2(s, c)));
  }

  /// Incorporates [rawDegrees] and returns the smoothed heading in `[0, 360)`.
  /// Ignores non-finite samples safely.
  double? update(double rawDegrees) {
    if (!rawDegrees.isFinite) {
      return current;
    }
    final rad = QiblaMath._toRadians(QiblaMath.normalize360(rawDegrees));
    final sampleCos = math.cos(rad);
    final sampleSin = math.sin(rad);

    if (_cos == null || _sin == null) {
      _cos = sampleCos;
      _sin = sampleSin;
      return current;
    }

    final nextCos = _cos! + alpha * (sampleCos - _cos!);
    final nextSin = _sin! + alpha * (sampleSin - _sin!);
    final magnitude = math.sqrt(nextCos * nextCos + nextSin * nextSin);

    if (magnitude < 1e-6) {
      // Exact opposite vector cancellation; snap cleanly to latest sample.
      _cos = sampleCos;
      _sin = sampleSin;
    } else {
      // Normalize back onto the unit circle to prevent radial shrink drift.
      _cos = nextCos / magnitude;
      _sin = nextSin / magnitude;
    }
    return current;
  }

  void reset() {
    _cos = null;
    _sin = null;
  }
}

/// Evaluates raw magnetometer field intensity (µT) against expected Earth field
/// strength from WMM2025 to flag nearby magnets or metal interference.
final class MagneticInterferenceDetector {
  MagneticInterferenceDetector({this.alpha = 0.2});

  static const double minHealthyUt = 18.0;
  static const double maxHealthyUt = 75.0;
  static const double maxDeviationFromExpectedUt = 22.0;

  final double alpha;
  double? _smoothedUt;

  double? get smoothedFieldUt => _smoothedUt;

  /// Updates the smoothed field magnitude and returns `true` when distorted.
  bool update({
    required double measuredFieldUt,
    required double expectedFieldUt,
  }) {
    if (!measuredFieldUt.isFinite || measuredFieldUt < 0) {
      return false;
    }
    final previous = _smoothedUt;
    final next = previous == null
        ? measuredFieldUt
        : previous + alpha * (measuredFieldUt - previous);
    _smoothedUt = next;

    return isDistorted(measuredFieldUt: next, expectedFieldUt: expectedFieldUt);
  }

  static bool isDistorted({
    required double measuredFieldUt,
    required double expectedFieldUt,
  }) {
    if (measuredFieldUt < minHealthyUt || measuredFieldUt > maxHealthyUt) {
      return true;
    }
    if (expectedFieldUt.isFinite && expectedFieldUt > 0) {
      return (measuredFieldUt - expectedFieldUt).abs() >
          maxDeviationFromExpectedUt;
    }
    return false;
  }

  void reset() {
    _smoothedUt = null;
  }
}

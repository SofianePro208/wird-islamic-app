import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:true_compass/true_compass.dart';

import '../domain/qibla_entities.dart';
import '../domain/qibla_sensor_source.dart';

/// Production sensor adapter combining [TrueCompass] (rotation vector + offline
/// WMM2025 declination) with `sensors_plus` raw magnetometer magnitude (µT) for
/// metallic interference detection.
class DeviceQiblaSensorSource implements QiblaSensorSource {
  DeviceQiblaSensorSource({
    required double initialLatitude,
    required double initialLongitude,
  }) : _compass = TrueCompass(
         options: CompassOptions(
           // Raw samples feed our own explicit sin/cos CircularHeadingSmoother.
           smoothing: const CompassSmoothing.none(),
           location: CompassLocation(
             latitude: initialLatitude,
             longitude: initialLongitude,
           ),
         ),
       );

  final TrueCompass _compass;

  @override
  Future<QiblaSensorAvailability> checkAvailability() async {
    try {
      final availability = await _compass.checkAvailability();
      return _mapAvailability(availability);
    } on MissingPluginException {
      return QiblaSensorAvailability.unsupported;
    } on PlatformException {
      return QiblaSensorAvailability.noSensor;
    }
  }

  @override
  Future<QiblaSensorAvailability> requestPermission() async {
    try {
      final availability = await _compass.requestPermission();
      return _mapAvailability(availability);
    } on MissingPluginException {
      return QiblaSensorAvailability.unsupported;
    } on PlatformException {
      return QiblaSensorAvailability.permissionDenied;
    }
  }

  @override
  void updateLocation({required double latitude, required double longitude}) {
    _compass.setLocation(
      CompassLocation(latitude: latitude, longitude: longitude),
    );
  }

  @override
  Stream<QiblaSensorReading> get readings {
    return _compass.headings.map(
      (event) => QiblaSensorReading(
        magneticHeadingDegrees: event.magneticHeading,
        trueHeadingDegrees: event.trueHeading,
        calibration: _mapCalibration(event.accuracy),
        errorDegrees: event.errorDegrees,
      ),
    );
  }

  @override
  Stream<double> get fieldStrengthUt {
    try {
      // Default 200ms sampling keeps battery draw low while detecting nearby metal/magnets.
      return magnetometerEventStream().map(
        (event) => math.sqrt(
          event.x * event.x + event.y * event.y + event.z * event.z,
        ),
      );
    } on MissingPluginException {
      return const Stream<double>.empty();
    } on PlatformException {
      return const Stream<double>.empty();
    }
  }

  @override
  Future<void> dispose() => _compass.dispose();

  QiblaSensorAvailability _mapAvailability(CompassAvailability availability) =>
      switch (availability) {
        CompassAvailability.available => QiblaSensorAvailability.available,
        CompassAvailability.noSensor => QiblaSensorAvailability.noSensor,
        CompassAvailability.permissionRequired =>
          QiblaSensorAvailability.permissionRequired,
        CompassAvailability.permissionDenied =>
          QiblaSensorAvailability.permissionDenied,
        CompassAvailability.insecureContext =>
          QiblaSensorAvailability.unsupported,
        CompassAvailability.unsupported => QiblaSensorAvailability.unsupported,
      };

  QiblaCalibrationLevel _mapCalibration(CompassAccuracy accuracy) =>
      switch (accuracy) {
        CompassAccuracy.unknown => QiblaCalibrationLevel.unknown,
        CompassAccuracy.unreliable => QiblaCalibrationLevel.unreliable,
        CompassAccuracy.low => QiblaCalibrationLevel.low,
        CompassAccuracy.medium => QiblaCalibrationLevel.medium,
        CompassAccuracy.high => QiblaCalibrationLevel.high,
      };
}

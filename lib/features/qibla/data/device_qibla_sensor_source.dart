import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/qibla_entities.dart';
import '../domain/qibla_sensor_source.dart';

/// Production sensor adapter backed directly by Wird's native Android Kotlin
/// compass (`SensorManager` + `GeomagneticField`) over [EventChannel] and
/// [MethodChannel]. Zero third-party compass plugin dependencies.
class DeviceQiblaSensorSource implements QiblaSensorSource {
  DeviceQiblaSensorSource({
    required this._initialLatitude,
    required this._initialLongitude,
    EventChannel? eventChannel,
    MethodChannel? controlChannel,
  }) : _eventChannel = eventChannel ?? const EventChannel(eventChannelName),
       _controlChannel =
           controlChannel ?? const MethodChannel(controlChannelName);

  static const String eventChannelName = 'com.wird.wird/compass';
  static const String controlChannelName = 'com.wird.wird/compass_control';

  final EventChannel _eventChannel;
  final MethodChannel _controlChannel;
  final double _initialLatitude;
  final double _initialLongitude;

  StreamController<double>? _fieldController;
  StreamSubscription<dynamic>? _sharedSubscription;
  StreamController<QiblaSensorReading>? _readingController;
  bool _locationSynced = false;
  bool _disposed = false;

  /// Parses a single native compass event map into a [QiblaSensorReading]
  /// and optional magnetometer field magnitude (µT).
  static ({QiblaSensorReading reading, double? fieldStrengthUt})? parseEvent(
    Object? raw,
  ) {
    if (raw is! Map) {
      return null;
    }
    final mag = (raw['magneticHeading'] as num?)?.toDouble();
    if (mag == null || !mag.isFinite) {
      return null;
    }
    final trueHeading = (raw['trueHeading'] as num?)?.toDouble();
    final declination = (raw['declination'] as num?)?.toDouble();
    final expectedUt = (raw['expectedFieldUt'] as num?)?.toDouble();
    final fieldUt = (raw['fieldStrengthUt'] as num?)?.toDouble();
    final accuracyRaw = (raw['accuracy'] as String?) ?? 'unknown';

    final calibration = switch (accuracyRaw) {
      'high' => QiblaCalibrationLevel.high,
      'medium' => QiblaCalibrationLevel.medium,
      'low' => QiblaCalibrationLevel.low,
      'unreliable' => QiblaCalibrationLevel.unreliable,
      _ => QiblaCalibrationLevel.unknown,
    };

    return (
      reading: QiblaSensorReading(
        magneticHeadingDegrees: mag,
        trueHeadingDegrees: (trueHeading != null && trueHeading.isFinite)
            ? trueHeading
            : null,
        calibration: calibration,
        declinationDegrees: (declination != null && declination.isFinite)
            ? declination
            : null,
        expectedFieldUt:
            (expectedUt != null && expectedUt.isFinite && expectedUt > 0)
            ? expectedUt
            : null,
      ),
      fieldStrengthUt: (fieldUt != null && fieldUt.isFinite && fieldUt >= 0)
          ? fieldUt
          : null,
    );
  }

  /// Queries native `android.hardware.GeomagneticField` for declination & µT
  /// intensity even when no magnetometer exists (used for digital fallback).
  Future<({double declinationDegrees, double expectedFieldUt})?>
  fetchGeomagneticInfo({
    required double latitude,
    required double longitude,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }
    try {
      final res = await _controlChannel.invokeMethod<Map<dynamic, dynamic>>(
        'getDeclination',
        <String, double>{'latitude': latitude, 'longitude': longitude},
      );
      final dec = (res?['declinationDegrees'] as num?)?.toDouble();
      final ut = (res?['expectedFieldUt'] as num?)?.toDouble();
      if (dec == null || ut == null || !dec.isFinite || !ut.isFinite) {
        return null;
      }
      return (declinationDegrees: dec, expectedFieldUt: ut);
    } on Object {
      return null;
    }
  }

  @override
  Future<QiblaSensorAvailability> checkAvailability() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return QiblaSensorAvailability.unsupported;
    }
    try {
      final res = await _controlChannel.invokeMethod<Map<dynamic, dynamic>>(
        'checkAvailability',
      );
      final status = (res?['status'] as String?) ?? 'no_sensor';
      final availability = switch (status) {
        'available' => QiblaSensorAvailability.available,
        'no_sensor' => QiblaSensorAvailability.noSensor,
        _ => QiblaSensorAvailability.unsupported,
      };
      if (!_locationSynced) {
        _locationSynced = true;
        updateLocation(
          latitude: _initialLatitude,
          longitude: _initialLongitude,
        );
      }
      return availability;
    } on MissingPluginException {
      return QiblaSensorAvailability.unsupported;
    } on PlatformException {
      return QiblaSensorAvailability.noSensor;
    }
  }

  @override
  Future<QiblaSensorAvailability> requestPermission() => checkAvailability();

  @override
  void updateLocation({required double latitude, required double longitude}) {
    if (_disposed ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    unawaited(
      _controlChannel
          .invokeMethod<void>('setLocation', <String, double>{
            'latitude': latitude,
            'longitude': longitude,
          })
          .catchError((Object _) {}),
    );
  }

  void _ensureNativeStream() {
    if (_disposed || _sharedSubscription != null) {
      return;
    }
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    _sharedSubscription = _eventChannel.receiveBroadcastStream().listen(
      (event) {
        final parsed = parseEvent(event);
        if (parsed == null) {
          return;
        }
        final readingCtrl = _readingController;
        if (readingCtrl != null &&
            !readingCtrl.isClosed &&
            readingCtrl.hasListener) {
          readingCtrl.add(parsed.reading);
        }
        final ut = parsed.fieldStrengthUt;
        final fieldCtrl = _fieldController;
        if (ut != null &&
            fieldCtrl != null &&
            !fieldCtrl.isClosed &&
            fieldCtrl.hasListener) {
          fieldCtrl.add(ut);
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        final readingCtrl = _readingController;
        if (readingCtrl != null &&
            !readingCtrl.isClosed &&
            readingCtrl.hasListener) {
          readingCtrl.addError(error, stackTrace);
        }
      },
    );
  }

  void _maybeStopNativeStream() {
    final hasReading = _readingController?.hasListener ?? false;
    final hasField = _fieldController?.hasListener ?? false;
    if (!hasReading && !hasField) {
      unawaited(_sharedSubscription?.cancel());
      _sharedSubscription = null;
    }
  }

  @override
  Stream<QiblaSensorReading> get readings {
    _readingController ??= StreamController<QiblaSensorReading>.broadcast(
      onListen: _ensureNativeStream,
      onCancel: _maybeStopNativeStream,
    );
    return _readingController!.stream;
  }

  @override
  Stream<double> get fieldStrengthUt {
    _fieldController ??= StreamController<double>.broadcast(
      onListen: _ensureNativeStream,
      onCancel: _maybeStopNativeStream,
    );
    return _fieldController!.stream;
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _sharedSubscription?.cancel();
    _sharedSubscription = null;
    await _readingController?.close();
    _readingController = null;
    await _fieldController?.close();
    _fieldController = null;
  }
}

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../prayer_times/presentation/prayer_providers.dart';
import '../data/device_qibla_sensor_source.dart';
import '../domain/qibla_entities.dart';
import '../domain/qibla_math.dart';
import '../domain/qibla_sensor_source.dart';

/// Overridable sensor provider disposed automatically when leaving the Qibla route.
final qiblaSensorSourceProvider = Provider.autoDispose<QiblaSensorSource>((
  ref,
) {
  final location = ref.read(prayerTimesProvider).settings.location;
  final source = DeviceQiblaSensorSource(
    initialLatitude: location.latitude,
    initialLongitude: location.longitude,
  );
  ref.onDispose(() {
    unawaited(source.dispose());
  });
  return source;
});

/// Lifecycle-aware controller driving smoothed true-north heading, magnetic
/// interference detection, alignment hysteresis, and no-sensor fallback.
final class QiblaCompassController extends Notifier<QiblaCompassState> {
  static const double _alignmentReleaseDegrees = 3.5;
  static const Duration _hapticCooldown = Duration(milliseconds: 1200);

  final CircularHeadingSmoother _smoother = CircularHeadingSmoother();
  final MagneticInterferenceDetector _interferenceDetector =
      MagneticInterferenceDetector();

  StreamSubscription<QiblaSensorReading>? _readingSub;
  StreamSubscription<double>? _fieldSub;
  bool _isPausedByLifecycle = false;
  bool _wasAlignedForHaptic = false;
  DateTime? _lastHapticAt;
  bool _isStarting = false;

  @override
  QiblaCompassState build() {
    // Watch the autoDispose sensor source so it remains alive exactly while
    // this controller is mounted, and disposes immediately on route pop.
    ref.watch(qiblaSensorSourceProvider);

    final location = ref.read(prayerTimesProvider).settings.location;
    final info = QiblaMath.calculate(
      latitude: location.latitude,
      longitude: location.longitude,
    );

    // Recalculate Qibla bearing & WMM2025 declination whenever the active city
    // or GPS coordinates change without tearing down active sensor streams.
    ref.listen(
      prayerTimesProvider.select(
        (s) => (
          lat: s.settings.location.latitude,
          lng: s.settings.location.longitude,
        ),
      ),
      (previous, next) {
        if (previous?.lat == next.lat && previous?.lng == next.lng) {
          return;
        }
        _onLocationUpdated(next.lat, next.lng);
      },
    );

    ref.onDispose(() {
      _stopSubscriptions();
    });

    unawaited(Future<void>.microtask(_initializeAndListen));
    return QiblaCompassState(info: info);
  }

  void _onLocationUpdated(double latitude, double longitude) {
    final nextInfo = QiblaMath.calculate(
      latitude: latitude,
      longitude: longitude,
    );
    ref
        .read(qiblaSensorSourceProvider)
        .updateLocation(latitude: latitude, longitude: longitude);

    final heading = state.smoothedHeadingTrueDegrees;
    final delta = heading == null
        ? null
        : QiblaMath.shortestSignedDelta(heading, nextInfo.bearingTrueDegrees);
    final isAligned =
        delta != null &&
        delta.abs() <= QiblaCompassState.alignmentToleranceDegrees;

    final fieldUt = _interferenceDetector.smoothedFieldUt;
    final interference = fieldUt != null
        ? MagneticInterferenceDetector.isDistorted(
            measuredFieldUt: fieldUt,
            expectedFieldUt: nextInfo.expectedFieldUt,
          )
        : state.isMagneticInterference;

    state = state.copyWith(
      info: nextInfo,
      alignmentDeltaDegrees: delta,
      clearAlignmentDelta: delta == null,
      isAligned: isAligned,
      isMagneticInterference: interference,
    );
  }

  Future<void> _initializeAndListen() async {
    if (!ref.mounted || _isStarting) {
      return;
    }
    _isStarting = true;
    try {
      final source = ref.read(qiblaSensorSourceProvider);
      final availability = await source.checkAvailability();
      if (!ref.mounted) {
        return;
      }

      if (source is DeviceQiblaSensorSource) {
        final loc = state.info;
        final geo = await source.fetchGeomagneticInfo(
          latitude: loc.latitude,
          longitude: loc.longitude,
        );
        if (geo != null && ref.mounted) {
          state = state.copyWith(
            info: QiblaMath.calculate(
              latitude: loc.latitude,
              longitude: loc.longitude,
              declinationDegrees: geo.declinationDegrees,
              expectedFieldUt: geo.expectedFieldUt,
            ),
          );
        }
      }

      if (availability != QiblaSensorAvailability.available) {
        _stopSubscriptions();
        state = state.copyWith(
          availability: availability,
          isCheckingSensor: false,
          isListening: false,
          clearHeading: true,
          clearAlignmentDelta: true,
          clearError: true,
        );
        return;
      }

      state = state.copyWith(
        availability: QiblaSensorAvailability.available,
        isCheckingSensor: false,
        clearError: true,
      );

      if (!_isPausedByLifecycle) {
        _startSubscriptions(source);
      }
    } catch (_) {
      if (!ref.mounted) {
        return;
      }
      _stopSubscriptions();
      state = state.copyWith(
        availability: QiblaSensorAvailability.noSensor,
        isCheckingSensor: false,
        isListening: false,
        clearHeading: true,
        clearAlignmentDelta: true,
        sensorErrorMessage: 'تعذّر الوصول إلى مستشعر البوصلة في هذا الجهاز.',
      );
    } finally {
      _isStarting = false;
    }
  }

  void _startSubscriptions(QiblaSensorSource source) {
    if (_readingSub != null) {
      return;
    }
    _readingSub = source.readings.listen(
      _onReading,
      onError: _onSensorError,
      cancelOnError: true,
    );
    _fieldSub = source.fieldStrengthUt.listen(
      _onFieldStrength,
      // Raw magnetometer fallback is optional for interference warnings; never
      // crash or disable heading if only the fused sensor exists.
      onError: (Object _) {},
    );
    if (ref.mounted) {
      state = state.copyWith(isListening: true);
    }
  }

  void _stopSubscriptions() {
    unawaited(_readingSub?.cancel());
    _readingSub = null;
    unawaited(_fieldSub?.cancel());
    _fieldSub = null;
    if (ref.mounted) {
      state = state.copyWith(isListening: false);
    }
  }

  void _onReading(QiblaSensorReading reading) {
    if (!ref.mounted) {
      return;
    }
    var nextInfo = state.info;
    final dec = reading.declinationDegrees;
    final expUt = reading.expectedFieldUt;
    if ((dec != null && (dec - nextInfo.declinationDegrees).abs() > 0.05) ||
        (expUt != null && (expUt - nextInfo.expectedFieldUt).abs() > 0.1)) {
      nextInfo = QiblaMath.calculate(
        latitude: nextInfo.latitude,
        longitude: nextInfo.longitude,
        declinationDegrees: dec ?? nextInfo.declinationDegrees,
        expectedFieldUt: expUt ?? nextInfo.expectedFieldUt,
      );
    }

    // Prefer true north heading; otherwise apply live GeomagneticField declination explicitly.
    final rawTrueHeading =
        reading.trueHeadingDegrees ??
        QiblaMath.magneticToTrueHeading(
          magneticHeadingDegrees: reading.magneticHeadingDegrees,
          declinationDegrees: nextInfo.declinationDegrees,
        );

    final smoothed = _smoother.update(rawTrueHeading);
    if (smoothed == null) {
      return;
    }

    final delta = QiblaMath.shortestSignedDelta(
      smoothed,
      nextInfo.bearingTrueDegrees,
    );
    final absDelta = delta.abs();
    final isAligned = absDelta <= QiblaCompassState.alignmentToleranceDegrees;

    var nextHapticCount = state.hapticTriggerCount;
    if (isAligned && !_wasAlignedForHaptic) {
      final now = DateTime.now();
      final last = _lastHapticAt;
      if (last == null || now.difference(last) >= _hapticCooldown) {
        _wasAlignedForHaptic = true;
        _lastHapticAt = now;
        nextHapticCount++;
      }
    } else if (absDelta > _alignmentReleaseDegrees) {
      _wasAlignedForHaptic = false;
    }

    state = state.copyWith(
      info: nextInfo,
      smoothedHeadingTrueDegrees: smoothed,
      rawMagneticHeadingDegrees: reading.magneticHeadingDegrees,
      calibration: reading.calibration,
      alignmentDeltaDegrees: delta,
      isAligned: isAligned,
      hapticTriggerCount: nextHapticCount,
      clearError: true,
    );
  }

  void _onFieldStrength(double fieldUt) {
    if (!ref.mounted) {
      return;
    }
    final isDistorted = _interferenceDetector.update(
      measuredFieldUt: fieldUt,
      expectedFieldUt: state.info.expectedFieldUt,
    );
    state = state.copyWith(
      fieldStrengthUt: _interferenceDetector.smoothedFieldUt,
      isMagneticInterference: isDistorted,
    );
  }

  void _onSensorError(Object error) {
    if (!ref.mounted) {
      return;
    }
    _stopSubscriptions();
    state = state.copyWith(
      availability: QiblaSensorAvailability.noSensor,
      isCheckingSensor: false,
      isListening: false,
      clearHeading: true,
      clearAlignmentDelta: true,
      sensorErrorMessage:
          'تعذّر قراءة مستشعر البوصلة. نعرض اتجاه القبلة رقمياً.',
    );
  }

  /// Pauses hardware sensor streams immediately when app moves to background.
  void pauseListening() {
    _isPausedByLifecycle = true;
    _stopSubscriptions();
  }

  /// Resumes hardware sensor streams when app returns to foreground.
  void resumeListening() {
    _isPausedByLifecycle = false;
    if (!ref.mounted || state.hasSensorFailure) {
      return;
    }
    if (state.isCheckingSensor) {
      unawaited(_initializeAndListen());
      return;
    }
    _smoother.reset();
    _startSubscriptions(ref.read(qiblaSensorSourceProvider));
  }

  /// Retries sensor initialization / permission request upon user action.
  Future<void> retrySensor() async {
    _smoother.reset();
    _interferenceDetector.reset();
    _wasAlignedForHaptic = false;
    state = state.copyWith(
      isCheckingSensor: true,
      clearError: true,
      clearHeading: true,
      clearAlignmentDelta: true,
      clearFieldStrength: true,
      isMagneticInterference: false,
    );

    if (state.availability == QiblaSensorAvailability.permissionRequired) {
      final res = await ref.read(qiblaSensorSourceProvider).requestPermission();
      if (!ref.mounted) {
        return;
      }
      if (res != QiblaSensorAvailability.available) {
        state = state.copyWith(availability: res, isCheckingSensor: false);
        return;
      }
    }

    await _initializeAndListen();
  }
}

final qiblaCompassProvider =
    NotifierProvider.autoDispose<QiblaCompassController, QiblaCompassState>(
      QiblaCompassController.new,
    );

import 'dart:async';

import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/errors/failures.dart';
import '../../../core/errors/result.dart';
import '../domain/prayer_entities.dart';
import '../domain/prayer_repositories.dart';

/// Device GPS implementation using `geolocator` with graceful error mapping
/// and 100% offline city labeling via [CitiesRepository].
final class GeolocatorLocationRepository implements LocationRepository {
  const GeolocatorLocationRepository({required this._citiesRepository});

  final CitiesRepository _citiesRepository;

  static const Duration _gpsTimeout = Duration(seconds: 12);

  @override
  Future<Result<PrayerLocation>> getCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const Err<PrayerLocation>(LocationFailure.serviceDisabled());
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        return const Err<PrayerLocation>(LocationFailure.permissionDenied());
      }

      if (permission == LocationPermission.deniedForever) {
        return const Err<PrayerLocation>(
          LocationFailure.permissionDeniedForever(),
        );
      }

      Position? position;
      try {
        position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.low,
            timeLimit: _gpsTimeout,
          ),
        );
      } on TimeoutException {
        position = await Geolocator.getLastKnownPosition();
      }

      if (position == null) {
        return const Err<PrayerLocation>(
          LocationFailure(
            code: 'location_unavailable',
            message: 'تعذّر الحصول على إحداثيات GPS حالياً. يمكنك إعادة المحاولة أو اختيار مدينتك يدوياً.',
          ),
        );
      }

      final localTz = await _readLocalTimezoneId();
      final nearest = await _citiesRepository.findNearest(
        latitude: position.latitude,
        longitude: position.longitude,
      );

      final location = PrayerLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        cityNameAr: nearest?.nameAr ?? 'الموقع الحالي',
        countryAr: nearest?.countryAr ?? '',
        timezoneId: localTz,
        source: LocationSourceType.gps,
      );

      return Success<PrayerLocation>(location);
    } on PermissionDeniedException {
      return const Err<PrayerLocation>(LocationFailure.permissionDenied());
    } on LocationServiceDisabledException {
      return const Err<PrayerLocation>(LocationFailure.serviceDisabled());
    } on Object catch (error) {
      return Err<PrayerLocation>(
        LocationFailure(
          code: 'location_error',
          message: 'حدث خطأ أثناء تحديد الموقع. يمكنك اختيار مدينتك يدوياً للمتابعة.',
          cause: error,
        ),
      );
    }
  }

  Future<String> _readLocalTimezoneId() async {
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      return info.identifier;
    } on Object {
      return 'Africa/Algiers';
    }
  }

  @override
  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();
}

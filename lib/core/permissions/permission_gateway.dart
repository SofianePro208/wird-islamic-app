/// Unified permission states used across Location, Notification, and Exact Alarm
/// features in subsequent phases.
enum AppPermissionState {
  granted,
  denied,
  deniedForever,
  serviceDisabled,
  restricted,
}

/// Abstract status contract for platform runtime permissions.
abstract interface class PermissionGateway {
  Future<AppPermissionState> checkLocationPermission();
  Future<AppPermissionState> requestLocationPermission();
  Future<AppPermissionState> checkNotificationPermission();
  Future<AppPermissionState> requestNotificationPermission();
  Future<bool> openAppSettings();
  Future<bool> openLocationSettings();
}

import 'qibla_entities.dart';

/// Abstraction over device compass and raw magnetometer streams so controllers
/// remain fully testable and clean of platform plugin coupling.
abstract interface class QiblaSensorSource {
  /// Checks whether the device has a usable compass / magnetometer sensor.
  Future<QiblaSensorAvailability> checkAvailability();

  /// Requests sensor permission on platforms that require it (no-op otherwise).
  Future<QiblaSensorAvailability> requestPermission();

  /// Updates the reference coordinates used for magnetic declination calculation.
  void updateLocation({required double latitude, required double longitude});

  /// Stream of unsmoothed heading and calibration samples.
  /// Must remain cold until subscribed and stop native sensors when cancelled.
  Stream<QiblaSensorReading> get readings;

  /// Optional stream of total magnetic field magnitude in microtesla (µT)
  /// used to detect metallic/magnetic interference.
  Stream<double> get fieldStrengthUt;

  /// Disposes underlying resources and stops hardware listeners.
  Future<void> dispose();
}

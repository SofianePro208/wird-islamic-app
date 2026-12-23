import 'package:flutter_test/flutter_test.dart';
import 'package:wird/features/qibla/domain/qibla_math.dart';

void main() {
  group('QiblaMath bearing, distance, and WMM2025 declination', () {
    test('computes accurate Qibla bearing and distance for Algiers', () {
      final info = QiblaMath.calculate(
        latitude: 36.7538,
        longitude: 3.0588,
        date: DateTime.utc(2026, 12, 23),
      );

      // Algiers faces East-Southeast toward Makkah (~105.4°, ~3,925 km).
      // On an 8-point compass rose, East covers 67.5°..112.5°.
      expect(info.bearingTrueDegrees, inInclusiveRange(104.5, 106.5));
      expect(info.distanceKm, inInclusiveRange(3890, 3960));
      expect(info.isDeclinationModelValid, isTrue);
      expect(info.declinationDegrees, inInclusiveRange(-2.0, 6.0));
      expect(info.expectedFieldUt, inInclusiveRange(35.0, 50.0));
      expect(QiblaMath.cardinalLabelAr(info.bearingTrueDegrees), 'الشرق');
    });

    test('computes reasonable Qibla bearings for major world cities', () {
      final paris = QiblaMath.calculate(latitude: 48.8566, longitude: 2.3522);
      final newYork = QiblaMath.calculate(
        latitude: 40.7128,
        longitude: -74.0060,
      );
      final tokyo = QiblaMath.calculate(latitude: 35.6762, longitude: 139.6503);

      expect(paris.bearingTrueDegrees, inInclusiveRange(118.0, 120.5));
      expect(
        QiblaMath.cardinalLabelAr(paris.bearingTrueDegrees),
        'الجنوب الشرقي',
      );
      expect(newYork.bearingTrueDegrees, inInclusiveRange(57.5, 59.5));
      expect(tokyo.bearingTrueDegrees, inInclusiveRange(292.0, 294.5));
    });

    test('applies magnetic declination wrap-around correctly', () {
      expect(
        QiblaMath.magneticToTrueHeading(
          magneticHeadingDegrees: 359.0,
          declinationDegrees: 2.5,
        ),
        closeTo(1.5, 1e-6),
      );
      expect(
        QiblaMath.magneticToTrueHeading(
          magneticHeadingDegrees: 1.0,
          declinationDegrees: -2.5,
        ),
        closeTo(358.5, 1e-6),
      );
    });

    test(
      'shortestSignedDelta picks the shortest arc across 359/0 boundary',
      () {
        expect(QiblaMath.shortestSignedDelta(350, 10), closeTo(20, 1e-6));
        expect(QiblaMath.shortestSignedDelta(10, 350), closeTo(-20, 1e-6));
        expect(QiblaMath.shortestSignedDelta(359, 1), closeTo(2, 1e-6));
        expect(QiblaMath.shortestSignedDelta(1, 359), closeTo(-2, 1e-6));
      },
    );

    test('maps Arabic 8-point cardinal labels accurately', () {
      expect(QiblaMath.cardinalLabelAr(0), 'الشمال');
      expect(QiblaMath.cardinalLabelAr(359), 'الشمال');
      expect(QiblaMath.cardinalLabelAr(90), 'الشرق');
      expect(QiblaMath.cardinalLabelAr(180), 'الجنوب');
      expect(QiblaMath.cardinalLabelAr(270), 'الغرب');
      expect(QiblaMath.cardinalLabelAr(315), 'الشمال الغربي');
    });
  });

  group('CircularHeadingSmoother (sin/cos vector low-pass)', () {
    test(
      'interpolates smoothly across 359° -> 1° without jumping via 180°',
      () {
        final smoother = CircularHeadingSmoother(alpha: 0.25);

        expect(smoother.update(359.0), closeTo(359.0, 1e-4));

        var prev = 359.0;
        for (var i = 0; i < 12; i++) {
          final next = smoother.update(1.0)!;
          final step = QiblaMath.shortestSignedDelta(prev, next);
          // Must always advance clockwise by a small positive delta toward 1°.
          expect(step, greaterThanOrEqualTo(0.0));
          expect(step, lessThanOrEqualTo(1.0));
          // Must never swing near the southern hemisphere (90°..270°).
          expect(next < 5.0 || next > 355.0, isTrue);
          prev = next;
        }

        expect(QiblaMath.shortestSignedDelta(prev, 1.0).abs(), lessThan(0.2));
      },
    );

    test('interpolates smoothly backwards across 1° -> 359°', () {
      final smoother = CircularHeadingSmoother(alpha: 0.3);

      expect(smoother.update(1.0), closeTo(1.0, 1e-4));
      final second = smoother.update(359.0)!;
      expect(QiblaMath.shortestSignedDelta(1.0, second), lessThan(0.0));
      expect(second < 2.0 || second > 358.0, isTrue);
    });

    test('ignores non-finite inputs and survives opposite 180° cancellation', () {
      final smoother = CircularHeadingSmoother(alpha: 0.5);

      expect(smoother.update(double.nan), isNull);
      expect(smoother.update(double.infinity), isNull);
      expect(smoother.update(0.0), closeTo(0.0, 1e-4));
      expect(smoother.update(double.nan), closeTo(0.0, 1e-4));

      // Exact opposite vector with alpha=0.5 cancels to (0,0) -> snaps cleanly.
      final flipped = smoother.update(180.0)!;
      expect(flipped.isFinite, isTrue);
      expect(flipped, closeTo(180.0, 1e-4));

      smoother.reset();
      expect(smoother.current, isNull);
    });
  });

  group('MagneticInterferenceDetector', () {
    test('accepts healthy Earth field and flags magnetic/metal distortion', () {
      final detector = MagneticInterferenceDetector(alpha: 0.5);
      const expectedUt = 43.0;

      expect(
        detector.update(measuredFieldUt: 44.0, expectedFieldUt: expectedUt),
        isFalse,
      );
      // Strong nearby magnet spikes above threshold after smoothing.
      expect(
        detector.update(measuredFieldUt: 140.0, expectedFieldUt: expectedUt),
        isTrue,
      );

      detector.reset();
      expect(
        detector.update(measuredFieldUt: 9.0, expectedFieldUt: expectedUt),
        isTrue,
      );
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:wird/core/errors/failures.dart';
import 'package:wird/core/errors/result.dart';

void main() {
  group('Result', () {
    test('Success exposes value and transforms with map', () {
      const result = Success<int>(10);
      expect(result.isSuccess, isTrue);
      expect(result.isFailure, isFalse);
      expect(result.valueOrNull, 10);
      expect(result.failureOrNull, isNull);

      final mapped = result.map((v) => v * 3);
      expect(mapped, const Success<int>(30));

      final text = result.when(
        success: (v) => 'ok:$v',
        failure: (f) => 'err:${f.code}',
      );
      expect(text, 'ok:10');
    });

    test('Err preserves failure across map and matches failure branch', () {
      const failure = NetworkFailure.noConnection();
      const result = Err<int>(failure);
      expect(result.isSuccess, isFalse);
      expect(result.isFailure, isTrue);
      expect(result.valueOrNull, isNull);
      expect(result.failureOrNull, failure);

      final mapped = result.map((v) => v.toString());
      expect(mapped.failureOrNull, failure);

      final code = result.when(success: (_) => 'ok', failure: (f) => f.code);
      expect(code, 'network_no_connection');
    });
  });
}

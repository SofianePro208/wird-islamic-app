import 'package:flutter_test/flutter_test.dart';
import 'package:wird/features/prayer_times/data/cities_repository_impl.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AssetCitiesRepository repo;

  setUp(() {
    repo = AssetCitiesRepository();
  });

  test(
    'contains all 58 Algerian wilayas with unique IDs and valid coordinates',
    () async {
      final all = await repo.loadAll();
      expect(all.length, greaterThanOrEqualTo(80));

      final ids = all.map((c) => c.id).toSet();
      expect(ids.length, all.length);

      final dzWilayas = all.where((c) => c.id.startsWith('dz-')).toList();
      expect(dzWilayas, hasLength(58));

      final codes = dzWilayas.map((c) => c.code).toSet();
      for (var i = 1; i <= 58; i++) {
        expect(codes, contains(i.toString().padLeft(2, '0')));
      }

      for (final city in all) {
        expect(city.nameAr.trim(), isNotEmpty);
        expect(city.countryAr.trim(), isNotEmpty);
        expect(city.latitude, inInclusiveRange(-90.0, 90.0));
        expect(city.longitude, inInclusiveRange(-180.0, 180.0));
        expect(city.timezoneId.trim(), isNotEmpty);
      }
    },
  );

  test(
    'searches cities using normalized Arabic text and wilaya code',
    () async {
      final oranByName = await repo.search('وهران');
      expect(oranByName.any((c) => c.id == 'dz-31'), isTrue);

      final oranByCode = await repo.search('31');
      expect(oranByCode.any((c) => c.id == 'dz-31'), isTrue);

      final makkahNormalized = await repo.search('مكه المكرمه');
      expect(makkahNormalized.any((c) => c.id == 'sa-makkah'), isTrue);
    },
  );

  test('findNearest returns Oran for coordinates near Oran', () async {
    final nearest = await repo.findNearest(latitude: 35.70, longitude: -0.64);
    expect(nearest?.id, 'dz-31');
  });
}

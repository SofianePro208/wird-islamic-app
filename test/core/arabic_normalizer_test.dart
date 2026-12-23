import 'package:flutter_test/flutter_test.dart';
import 'package:wird/core/utils/arabic_normalizer.dart';

void main() {
  group('ArabicNormalizer', () {
    test('removeTashkeel strips harakat, shadda, sukun, and tatweel', () {
      const uthmani = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ';
      expect(
        ArabicNormalizer.removeTashkeel(uthmani),
        'بسم ٱلله ٱلرحمن ٱلرحيم',
      );
    });

    test('normalizeForSearch unifies alef, ya, ta marbuta, and hamzas', () {
      expect(
        ArabicNormalizer.normalizeForSearch('أُؤْمِنُ إِيمانًا آياتٌ ٱلْهُدَى'),
        'اومن ايمانا ايات الهدي',
      );
      expect(
        ArabicNormalizer.normalizeForSearch('الصَّلَاةُ وَالزَّكَاةُ'),
        'الصلاه والزكاه',
      );
      expect(
        ArabicNormalizer.normalizeForSearch('مَسْئُولٌ وَشَيْءٌ'),
        'مسيول وشي',
      );
    });

    test(
      'normalizeForSearch matches plain user query against Uthmani ayah',
      () {
        const uthmaniAyah = 'أَلَا بِذِكْرِ ٱللَّهِ تَطْمَئِنُّ ٱلْقُلُوبُ';
        const userQuery = 'الا بذكر الله تطمين القلوب';
        expect(
          ArabicNormalizer.normalizeForSearch(uthmaniAyah),
          ArabicNormalizer.normalizeForSearch(userQuery),
        );
      },
    );

    test('toArabicDigits and toWesternDigits round-trip accurately', () {
      expect(
        ArabicNormalizer.toArabicDigits('2026-12-22 05:30'),
        '٢٠٢٦-١٢-٢٢ ٠٥:٣٠',
      );
      expect(ArabicNormalizer.toWesternDigits('٢٠٢٦/۰۵/۳۰'), '2026/05/30');
    });

    test('formatNumber respects Arabic digit toggle', () {
      expect(ArabicNormalizer.formatNumber(114), '114');
      expect(ArabicNormalizer.formatNumber(114, useArabicDigits: true), '١١٤');
    });
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/constants/app_constants.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/features/asma_allah/data/asma_repository.dart';
import 'package:wird/features/asma_allah/domain/asma_entities.dart';
import 'package:wird/features/asma_allah/presentation/asma_providers.dart';
import 'package:wird/features/asma_allah/presentation/asma_screen.dart';
import 'package:wird/features/hadith/data/hadith_repository.dart';
import 'package:wird/features/hadith/domain/hadith_entities.dart';
import 'package:wird/features/hadith/presentation/hadith_detail_screen.dart';
import 'package:wird/features/hadith/presentation/hadith_list_screen.dart';
import 'package:wird/features/hadith/presentation/hadith_providers.dart';
import 'package:wird/features/hadith/presentation/hadith_share_card_screen.dart';
import 'package:wird/features/zakat/data/zakat_preferences_repository.dart';
import 'package:wird/features/zakat/domain/zakat_entities.dart';
import 'package:wird/features/zakat/presentation/zakat_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<NawawiHadith> loadedHadiths;
  late List<AllahName> loadedNames;

  setUpAll(() {
    final nawawiRaw = File(HadithRepository.assetPath).readAsStringSync();
    final nawawiJson = jsonDecode(nawawiRaw) as List<dynamic>;
    loadedHadiths = nawawiJson
        .map((e) => NawawiHadith.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);

    final asmaRaw = File(AsmaRepository.assetPath).readAsStringSync();
    final asmaJson = jsonDecode(asmaRaw) as List<dynamic>;
    loadedNames = asmaJson
        .map((e) => AllahName.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  });

  group('Phase 10 offline dataset integrity', () {
    test('nawawi_40.json contains exactly 42 complete non-empty hadiths', () {
      expect(loadedHadiths, hasLength(42));
      expect(
        loadedHadiths.map((h) => h.id).toList(),
        List<int>.generate(42, (i) => i + 1),
      );
      final titles = <String>{};
      for (final h in loadedHadiths) {
        expect(h.title, isNotEmpty);
        expect(
          titles.add(h.title),
          isTrue,
          reason: 'Duplicate title: ${h.title}',
        );
        expect(h.text.length, greaterThanOrEqualTo(150));
        expect(h.narrator, isNotEmpty);
        expect(h.source, isNotEmpty);
        expect(h.explanation.length, greaterThanOrEqualTo(100));
        expect(h.benefits.length, greaterThanOrEqualTo(3));
        expect(h.text.contains('<'), isFalse);
        expect(h.explanation.contains('<'), isFalse);
      }
    });

    test('asma_allah.json contains exactly 99 complete non-empty names', () {
      expect(loadedNames, hasLength(99));
      expect(
        loadedNames.map((n) => n.id).toList(),
        List<int>.generate(99, (i) => i + 1),
      );
      final plainNames = <String>{};
      final leakedHeader = RegExp(r'^[٠-٩\d]+\s*[-–]');
      for (final n in loadedNames) {
        expect(n.name, isNotEmpty);
        expect(
          plainNames.add(n.name),
          isTrue,
          reason: 'Duplicate name: ${n.name}',
        );
        expect(n.nameArabic, isNotEmpty);
        expect(n.meaning, isNotEmpty);
        expect(n.reflection, isNotEmpty);
        expect(leakedHeader.hasMatch(n.reflection), isFalse);
      }
    });
  });

  group('Hadith search, favorites, and daily rotation', () {
    test('normalizes Arabic search queries and supports number matching', () {
      final byWord = HadithRepository.filter(
        hadiths: loadedHadiths,
        query: 'الاعمال بالنيات',
      );
      expect(byWord.any((h) => h.id == 1), isTrue);

      final byArabicNum = HadithRepository.filter(
        hadiths: loadedHadiths,
        query: '٤٢',
      );
      expect(byArabicNum.map((h) => h.id), contains(42));

      final favOnly = HadithRepository.filter(
        hadiths: loadedHadiths,
        query: '',
        favorites: const <int>{1, 19},
        favoritesOnly: true,
      );
      expect(favOnly.map((h) => h.id).toList(), <int>[1, 19]);
    });

    test(
      'DailyHadithSelector is deterministic per calendar day and cycles all 42',
      () {
        final morning = DateTime(2026, 12, 23, 6);
        final night = DateTime(2026, 12, 23, 23, 59);
        expect(
          DailyHadithSelector.selectForDate(loadedHadiths, morning)?.id,
          DailyHadithSelector.selectForDate(loadedHadiths, night)?.id,
        );

        final seenIds = <int>{};
        for (var d = 0; d < 42; d++) {
          final date = DateTime(2026).add(Duration(days: d));
          final picked = DailyHadithSelector.selectForDate(
            loadedHadiths,
            date,
          )!;
          seenIds.add(picked.id);
        }
        expect(seenIds, hasLength(42));
      },
    );

    test('persists hadith and asma favorites safely', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final hadithRepo = HadithRepository(prefs: prefs);
      await hadithRepo.saveFavorites(<int>{1, 42});
      expect(hadithRepo.loadFavorites(), <int>{1, 42});

      final asmaRepo = AsmaRepository(prefs: prefs);
      await asmaRepo.saveFavorites(<int>{1, 99});
      expect(asmaRepo.loadFavorites(), <int>{1, 99});
    });

    test(
      'AsmaRepository filters by normalized query, favorites, and evidence',
      () {
        final byName = AsmaRepository.filter(
          names: loadedNames,
          query: 'الشافي',
        );
        expect(byName.any((n) => n.name == 'الشافي'), isTrue);

        final byNumber = AsmaRepository.filter(names: loadedNames, query: '1');
        expect(byNumber.any((n) => n.id == 1), isTrue);

        final withEv = AsmaRepository.filter(
          names: loadedNames,
          query: '',
          mode: AsmaFilterMode.withEvidence,
        );
        expect(withEv, isNotEmpty);
        expect(withEv.every((n) => n.hasQuranEvidence), isTrue);
      },
    );
  });

  group('ZakatCalculator exhaustive logic', () {
    test('returns 0 zakat when net pool is below gold Nisab', () {
      final res = ZakatCalculator.compute(
        const ZakatInput(cash: 500000, goldPricePerGram24: 10000),
      );
      expect(res.nisabValue, 850000);
      expect(res.hasValidNisabPrice, isTrue);
      expect(res.meetsNisab, isFalse);
      expect(res.zakatDue, 0);
    });

    test('calculates exact 2.5% when net pool equals Nisab exactly', () {
      final res = ZakatCalculator.compute(
        const ZakatInput(cash: 850000, goldPricePerGram24: 10000),
      );
      expect(res.nisabValue, 850000);
      expect(res.meetsNisab, isTrue);
      expect(res.zakatDue, closeTo(21250, 0.001));
    });

    test('calculates 2.5% above Nisab and supports silver 595g benchmark', () {
      final res = ZakatCalculator.compute(
        const ZakatInput(
          cash: 150000,
          silverPricePerGram: 200,
          nisabStandard: NisabStandard.silver,
        ),
      );
      expect(res.nisabValue, 119000);
      expect(res.meetsNisab, isTrue);
      expect(res.zakatDue, closeTo(3750, 0.001));
    });

    test(
      'converts 24k, 21k, and 18k gold accurately to pure 24k equivalent',
      () {
        final res = ZakatCalculator.compute(
          const ZakatInput(
            gold24Grams: 10,
            gold21Grams: 24,
            gold18Grams: 24,
            goldPricePerGram24: 10000,
          ),
        );
        expect(res.gold24From21Grams, closeTo(21, 0.0001));
        expect(res.gold24From18Grams, closeTo(18, 0.0001));
        expect(res.pureGoldEquivalentGrams, closeTo(49, 0.0001));
        expect(res.goldValue, closeTo(490000, 0.001));
        expect(res.meetsNisab, isFalse);
        expect(res.zakatDue, 0);
      },
    );

    test('subtracts due debts and clamps excess debt cleanly to 0', () {
      final droppedBelow = ZakatCalculator.compute(
        const ZakatInput(
          cash: 1000000,
          tradeAndStocks: 200000,
          debts: 500000,
          goldPricePerGram24: 10000,
        ),
      );
      expect(droppedBelow.grossAssets, 1200000);
      expect(droppedBelow.netZakatablePool, 700000);
      expect(droppedBelow.meetsNisab, isFalse);
      expect(droppedBelow.zakatDue, 0);

      final excessDebt = ZakatCalculator.compute(
        const ZakatInput(
          cash: 100000,
          debts: 500000,
          goldPricePerGram24: 10000,
        ),
      );
      expect(excessDebt.netZakatablePool, 0);
      expect(excessDebt.zakatDue, 0);
    });

    test('handles negative, NaN, and invalid inputs safely', () {
      final res = ZakatCalculator.compute(
        const ZakatInput(
          cash: -1000,
          gold24Grams: double.nan,
          silverGrams: double.infinity,
          debts: -500,
          goldPricePerGram24: -100,
        ),
      );
      expect(res.netZakatablePool, 0);
      expect(res.nisabValue, 0);
      expect(res.hasValidNisabPrice, isFalse);
      expect(res.zakatDue, 0);

      expect(ZakatCalculator.parseAmount('١٣٥٠٠').value, 13500);
      expect(ZakatCalculator.parseAmount('1,250.50').value, 1250.5);
      expect(ZakatCalculator.parseAmount('-5').isValid, isFalse);
      expect(ZakatCalculator.parseAmount('abc').isValid, isFalse);
    });

    test(
      'persists Zakat currency, Nisab, and last entered gram prices',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final repo = ZakatPreferencesRepository(prefs);
        expect(repo.load().currency, ZakatCurrency.dzd);
        expect(repo.load().nisabStandard, NisabStandard.gold);

        await repo.save(
          const ZakatSavedSettings(
            currency: ZakatCurrency.sar,
            nisabStandard: NisabStandard.silver,
            goldPricePerGram24: 340.5,
            silverPricePerGram: 4.2,
          ),
        );
        final loaded = repo.load();
        expect(loaded.currency, ZakatCurrency.sar);
        expect(loaded.nisabStandard, NisabStandard.silver);
        expect(loaded.goldPricePerGram24, 340.5);
        expect(loaded.silverPricePerGram, 4.2);
      },
    );
  });

  group('Phase 10 UI checks at 360x640 with maximum UI font scale', () {
    Widget wrapScreen(Widget child, List<dynamic> overrides) {
      return ProviderScope(
        overrides: overrides.cast(),
        child: MaterialApp(
          theme: WirdTheme.light(),
          builder: (context, appChild) => Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(
                  AppConstants.maxUiFontScale,
                ),
              ),
              child: appChild!,
            ),
          ),
          home: child,
        ),
      );
    }

    testWidgets('HadithListScreen renders and searches with zero overflow', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        wrapScreen(const HadithListScreen(), [
          sharedPreferencesProvider.overrideWithValue(prefs),
          nawawiHadithsProvider.overrideWith((ref) async => loadedHadiths),
        ]),
      );
      await tester.pumpAndSettle();

      expect(find.text('الأربعون النووية'), findsOneWidget);
      expect(find.text('الأعمال بالنيات'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('HadithDetailScreen renders full content with zero overflow', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        wrapScreen(const HadithDetailScreen(hadithId: 1), [
          sharedPreferencesProvider.overrideWithValue(prefs),
          nawawiHadithsProvider.overrideWith((ref) async => loadedHadiths),
        ]),
      );
      await tester.pumpAndSettle();

      expect(find.text('الأعمال بالنيات'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('بطاقة صورة'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('بطاقة صورة'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'HadithShareCardScreen renders 4 templates with zero overflow',
      (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          wrapScreen(const HadithShareCardScreen(hadithId: 16), [
            sharedPreferencesProvider.overrideWithValue(prefs),
            nawawiHadithsProvider.overrideWith((ref) async => loadedHadiths),
          ]),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('زمردي'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('زمردي'), findsOneWidget);
        expect(find.text('ورق دافئ'), findsOneWidget);
        expect(find.text('تدرّج ليلي'), findsOneWidget);
        expect(find.text('ذهبي مطفأ'), findsOneWidget);
        expect(find.text('أزرق فجري'), findsOneWidget);
        expect(find.text('داكن بسيط'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('AsmaScreen renders grid and list views with zero overflow', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        wrapScreen(const AsmaScreen(), [
          sharedPreferencesProvider.overrideWithValue(prefs),
          asmaNamesProvider.overrideWith((ref) async => loadedNames),
        ]),
      );
      await tester.pumpAndSettle();

      expect(find.text('أسماء الله الحسنى'), findsOneWidget);
      expect(find.text(loadedNames.first.nameArabic), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('عرض كقائمة'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'ZakatScreen renders DZD default and calculates with zero overflow',
      (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          wrapScreen(const ZakatScreen(), [
            sharedPreferencesProvider.overrideWithValue(prefs),
          ]),
        );
        await tester.pumpAndSettle();

        expect(find.text('حاسبة الزكاة'), findsOneWidget);
        expect(find.text('الدينار الجزائري (د.ج)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

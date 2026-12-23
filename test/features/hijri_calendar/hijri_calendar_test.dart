import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/core/storage/preferences_repository.dart';
import 'package:wird/features/hijri_calendar/domain/hijri_calendar_service.dart';
import 'package:wird/features/hijri_calendar/presentation/hijri_calendar_view.dart';
import 'package:wird/features/prayer_times/presentation/prayer_providers.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
  });

  group('HijriCalendarService conversion & offset', () {
    test('toHijriWithOffset and toGregorianWithOffset round-trip for every offset -2..+2', () {
      final sampleDates = [
        DateTime.utc(2026, 12, 23),
        DateTime.utc(2027, 2, 8),
        DateTime.utc(2027, 6, 6),
        DateTime.utc(2028),
      ];

      for (final offset in [-2, -1, 0, 1, 2]) {
        for (final date in sampleDates) {
          final hijri = HijriCalendarService.toHijriWithOffset(
            date,
            offsetDays: offset,
          );
          final back = HijriCalendarService.toGregorianWithOffset(
            year: hijri.year,
            month: hijri.month,
            day: hijri.day,
            offsetDays: offset,
          );
          expect(back, equals(date));
        }
      }
    });

    test('offset shifts upcoming Islamic events countdown by exact day delta', () {
      final today = DateTime.utc(2026, 12, 23);
      final base = HijriCalendarService.upcomingEvents(today: today);
      final plusOne = HijriCalendarService.upcomingEvents(
        today: today,
        offsetDays: 1,
      );
      final minusOne = HijriCalendarService.upcomingEvents(
        today: today,
        offsetDays: -1,
      );

      final ramadanBase = base.firstWhere(
        (e) => e.definition.key == 'ramadan_start',
      );
      final ramadanPlus = plusOne.firstWhere(
        (e) => e.definition.key == 'ramadan_start',
      );
      final ramadanMinus = minusOne.firstWhere(
        (e) => e.definition.key == 'ramadan_start',
      );

      // +1 local sighting puts Ramadan 1 day closer; -1 puts it 1 day further.
      expect(ramadanPlus.daysRemaining, ramadanBase.daysRemaining - 1);
      expect(ramadanMinus.daysRemaining, ramadanBase.daysRemaining + 1);

      // List must be sorted ascending and include core required occasions.
      for (var i = 1; i < base.length; i++) {
        expect(
          base[i].daysRemaining,
          greaterThanOrEqualTo(base[i - 1].daysRemaining),
        );
      }
      final keys = base.map((e) => e.definition.key).toSet();
      expect(
        keys,
        containsAll([
          'hijri_new_year',
          'ashura',
          'ramadan_start',
          'laylat_al_qadr',
          'eid_al_fitr',
          'arafah',
          'eid_al_adha',
        ]),
      );
    });

    test(
      'buildMonthGrid aligns Saturday-first leading slots and flags occasions',
      () {
        final grid = HijriCalendarService.buildMonthGrid(
          year: 1448,
          month: 9, // Ramadan
          offsetDays: 0,
          today: DateTime.utc(2026, 12, 23),
        );
        expect(grid.monthNameAr, 'رمضان');
        expect(grid.leadingEmptySlots, inInclusiveRange(0, 6));
        expect(grid.cells.length, anyOf(29, 30));
        expect(grid.cells.first.event?.key, 'ramadan_start');
        expect(
          grid.cells.firstWhere((c) => c.hijriDay == 27).event?.key,
          'laylat_al_qadr',
        );
      },
    );
  });

  group('HijriCalendarScreen widget test', () {
    testWidgets(
      'renders dual calendar and events cleanly at 360x640 with offset',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({'pref_hijri_offset_days': 1});
        final prefs = await SharedPreferences.getInstance();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              preferencesRepositoryProvider.overrideWithValue(
                SharedPreferencesRepository(prefs),
              ),
              clockProvider.overrideWith(
                (ref) => Stream<DateTime>.value(DateTime.utc(2026, 12, 23, 10)),
              ),
            ],
            child: MaterialApp(
              theme: WirdTheme.light(),
              home: const Directionality(
                textDirection: TextDirection.rtl,
                child: HijriCalendarScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('تصحيح: +1 يوم'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('المناسبات الإسلامية القادمة'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('المناسبات الإسلامية القادمة'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

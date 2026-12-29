import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/utils/wird_number_formatter.dart';
import '../../prayer_times/domain/prayer_calculator.dart';
import '../../prayer_times/presentation/prayer_providers.dart';
import '../../quran/presentation/khatmah_providers.dart';
import '../domain/ramadan_entities.dart';
import 'ramadan_providers.dart';

/// Complete Ramadan Mode hub: Countdown, quick Khatmah plans (1/2/3),
/// offline Imsakiyah timetable with high-res PNG/PDF export, and 30-day tracker.
class RamadanScreen extends ConsumerStatefulWidget {
  const RamadanScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<RamadanScreen> createState() => _RamadanScreenState();
}

class _RamadanScreenState extends ConsumerState<RamadanScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final GlobalKey _imsakiyahCaptureKey = GlobalKey();
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      initialIndex: widget.initialTab.clamp(0, 2),
      vsync: this,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<Uint8List?> _captureImsakiyahPng() async {
    final boundary =
        _imsakiyahCaptureKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: 2.2);
    try {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  Future<void> _exportImsakiyah({required bool asPdf}) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final png = await _captureImsakiyahPng();
      if (png == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('افتح تبويب الإمساكية أولاً ثم أعد المحاولة.'),
            ),
          );
        }
        return;
      }
      final tempDir = await getTemporaryDirectory();
      final ts = DateTime.now().millisecondsSinceEpoch;
      final file = asPdf
          ? File(p.join(tempDir.path, 'wird_imsakiyah_$ts.pdf'))
          : File(p.join(tempDir.path, 'wird_imsakiyah_$ts.png'));
      final bytes = asPdf
          ? await ImsakiyahPdfExporter.buildPdfFromImage(png)
          : png;
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(file.path, mimeType: asPdf ? 'application/pdf' : 'image/png'),
          ],
          text: 'إمساكية شهر رمضان المبارك — تطبيق وِرد',
        ),
      );
      if (file.existsSync()) {
        unawaited(
          Future<void>.delayed(const Duration(minutes: 2), () {
            if (file.existsSync()) {
              file.deleteSync();
            }
          }),
        );
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر تصدير الإمساكية حالياً.')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _applyRamadanKhatmah(int targetKhatmahs) async {
    final now = DateTime.now();
    // 1 khatmah = 30 days (~21 p/day); 2 = 41 p/day (15 days/khatmah); 3 = 61 p/day (10 days/khatmah).
    final days = switch (targetKhatmahs) {
      2 => 15,
      3 => 10,
      _ => 30,
    };
    await ref
        .read(khatmahProvider.notifier)
        .createByDays(totalDays: days, today: now);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          targetKhatmahs == 1
              ? 'تم تفعيل خطة ختمة واحدة (604 صفحة خلال 30 يوماً).'
              : 'تم ضبط الورد الحالي لإتمام $targetKhatmahs ختمات في رمضان (دورة كل $days يوماً).',
        ),
      ),
    );
    unawaited(context.push(AppRoutes.quranKhatmah));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final ramadanState = ref.watch(ramadanProvider);
    final rows = ref.watch(ramadanImsakiyahProvider);
    final prayerState = ref.watch(prayerTimesProvider);
    final userPrefs = ref.watch(userPreferencesProvider);
    final useArabicDigits = userPrefs.useArabicDigits;
    final now = ref.watch(clockProvider).asData?.value ?? DateTime.now();
    final countdown = ImsakiyahCalculator.countdown(
      schedule: prayerState.schedule,
      now: now,
      imsakOffsetMinutes: ramadanState.prefs.imsakOffsetMinutes,
    );
    final yearLabel = ArabicNormalizer.formatNumber(
      ramadanState.targetHijriYear,
      useArabicDigits: useArabicDigits,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text('وضع رمضان $yearLabel هـ'),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(text: 'نظرة عامة'),
            Tab(text: 'إمساكية الشهر'),
            Tab(text: 'متابعة رمضان'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _OverviewTab(
            ramadanState: ramadanState,
            countdown: countdown,
            cityNameAr: prayerState.settings.location.cityNameAr,
            methodLabelAr: userPrefs.calculationMethod.labelAr,
            useArabicDigits: useArabicDigits,
            ext: ext,
            onToggleManual: (v) => unawaited(
              ref.read(ramadanProvider.notifier).setManualPreview(enabled: v),
            ),
            onApplyKhatmah: (n) => unawaited(_applyRamadanKhatmah(n)),
          ),
          _ImsakiyahTab(
            captureKey: _imsakiyahCaptureKey,
            rows: rows,
            cityNameAr: prayerState.settings.location.cityNameAr,
            methodLabelAr: userPrefs.calculationMethod.labelAr,
            hijriYearLabel: yearLabel,
            useArabicDigits: useArabicDigits,
            exporting: _exporting,
            onExportImage: () => unawaited(_exportImsakiyah(asPdf: false)),
            onExportPdf: () => unawaited(_exportImsakiyah(asPdf: true)),
          ),
          _TrackerTab(
            ramadanState: ramadanState,
            dayCount: rows.isEmpty ? 30 : rows.length,
            useArabicDigits: useArabicDigits,
            theme: theme,
            ext: ext,
            onToggle: (day, field) => unawaited(
              ref.read(ramadanProvider.notifier).toggleDayField(day, field),
            ),
          ),
        ],
      ),
    );
  }
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({
    required this.ramadanState,
    required this.countdown,
    required this.cityNameAr,
    required this.methodLabelAr,
    required this.useArabicDigits,
    required this.ext,
    required this.onToggleManual,
    required this.onApplyKhatmah,
  });

  final RamadanState ramadanState;
  final RamadanCountdownInfo countdown;
  final String cityNameAr;
  final String methodLabelAr;
  final bool useArabicDigits;
  final WirdThemeColors ext;
  final ValueChanged<bool> onToggleManual;
  final ValueChanged<int> onApplyKhatmah;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final remainingText = PrayerCalculator.formatCountdown(
      countdown.remaining,
      useArabicDigits: useArabicDigits,
    );
    final targetText = PrayerCalculator.formatTime24(
      countdown.targetTime,
      useArabicDigits: useArabicDigits,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [ext.heroGradientStart, ext.heroGradientEnd],
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${countdown.labelAr} • $cityNameAr',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: ext.goldAccent,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                remainingText,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.center,
                style: theme.textTheme.displaySmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'الساعة $targetText • $methodLabelAr',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.88),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: SwitchListTile(
            title: Text(
              'معاينة وتفعيل وضع رمضان يدوياً',
              style: theme.textTheme.titleSmall,
            ),
            subtitle: const Text(
              'يتفعّل تلقائياً طوال شهر رمضان مع احترام إزاحة التاريخ الهجري.',
            ),
            value: ramadanState.prefs.manualPreviewEnabled,
            onChanged: onToggleManual,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'خطط الختمة الرمضانية السريعة',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: () => onApplyKhatmah(1),
              icon: const Icon(Icons.menu_book_rounded, size: 18),
              label: const Text('ختمة واحدة (30 يوم)'),
            ),
            FilledButton.tonalIcon(
              onPressed: () => onApplyKhatmah(2),
              icon: const Icon(Icons.auto_stories_rounded, size: 18),
              label: const Text('ختمتان (15 يوم/ختمة)'),
            ),
            FilledButton.tonalIcon(
              onPressed: () => onApplyKhatmah(3),
              icon: const Icon(Icons.workspace_premium_outlined, size: 18),
              label: const Text('3 ختمات (10 أيام/ختمة)'),
            ),
          ],
        ),
      ],
    );
  }
}

class _ImsakiyahTab extends StatelessWidget {
  const _ImsakiyahTab({
    required this.captureKey,
    required this.rows,
    required this.cityNameAr,
    required this.methodLabelAr,
    required this.hijriYearLabel,
    required this.useArabicDigits,
    required this.exporting,
    required this.onExportImage,
    required this.onExportPdf,
  });

  final GlobalKey captureKey;
  final List<ImsakiyahDayRow> rows;
  final String cityNameAr;
  final String methodLabelAr;
  final String hijriYearLabel;
  final bool useArabicDigits;
  final bool exporting;
  final VoidCallback onExportImage;
  final VoidCallback onExportPdf;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: exporting ? null : onExportImage,
              icon: const Icon(Icons.image_outlined, size: 18),
              label: const Text('مشاركة كصورة'),
            ),
            FilledButton.icon(
              onPressed: exporting ? null : onExportPdf,
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: const Text('تصدير PDF للطباعة'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: RepaintBoundary(
            key: captureKey,
            child: Container(
              color: theme.colorScheme.surface,
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'إمساكية رمضان $hijriYearLabel هـ — $cityNameAr',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$methodLabelAr • الإمساك قبل الفجر بـ 10 دقائق',
                    style: theme.textTheme.labelSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  DataTable(
                    columnSpacing: 14,
                    horizontalMargin: 8,
                    headingRowHeight: 38,
                    dataRowMinHeight: 34,
                    dataRowMaxHeight: 38,
                    columns: const [
                      DataColumn(label: Text('رمضان')),
                      DataColumn(label: Text('الميلادي')),
                      DataColumn(label: Text('الإمساك')),
                      DataColumn(label: Text('الفجر')),
                      DataColumn(label: Text('الشروق')),
                      DataColumn(label: Text('الظهر')),
                      DataColumn(label: Text('العصر')),
                      DataColumn(label: Text('المغرب')),
                      DataColumn(label: Text('العشاء')),
                    ],
                    rows: [
                      for (final r in rows)
                        DataRow(
                          color: r.isLastTenNights
                              ? WidgetStatePropertyAll(
                                  ext.goldContainer.withValues(alpha: 0.45),
                                )
                              : null,
                          cells: [
                            DataCell(
                              Text(
                                '${ArabicNormalizer.formatNumber(r.hijriDay, useArabicDigits: useArabicDigits)}${r.isOddNight ? ' ★' : ''}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                WirdNumberFormatter.formatDate(
                                  r.gregorianDate,
                                  'd/M',
                                  useArabicDigits: useArabicDigits,
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                PrayerCalculator.formatTime24(
                                  r.imsak,
                                  useArabicDigits: useArabicDigits,
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                PrayerCalculator.formatTime24(
                                  r.fajr,
                                  useArabicDigits: useArabicDigits,
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                PrayerCalculator.formatTime24(
                                  r.sunrise,
                                  useArabicDigits: useArabicDigits,
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                PrayerCalculator.formatTime24(
                                  r.dhuhr,
                                  useArabicDigits: useArabicDigits,
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                PrayerCalculator.formatTime24(
                                  r.asr,
                                  useArabicDigits: useArabicDigits,
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                PrayerCalculator.formatTime24(
                                  r.maghrib,
                                  useArabicDigits: useArabicDigits,
                                ),
                                style: TextStyle(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                PrayerCalculator.formatTime24(
                                  r.isha,
                                  useArabicDigits: useArabicDigits,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TrackerTab extends StatelessWidget {
  const _TrackerTab({
    required this.ramadanState,
    required this.dayCount,
    required this.useArabicDigits,
    required this.theme,
    required this.ext,
    required this.onToggle,
  });

  final RamadanState ramadanState;
  final int dayCount;
  final bool useArabicDigits;
  final ThemeData theme;
  final WirdThemeColors ext;
  final void Function(int day, String field) onToggle;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      itemCount: dayCount,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final day = index + 1;
        final log = ramadanState.logForDay(day);
        final dayLabel = ArabicNormalizer.formatNumber(
          day,
          useArabicDigits: useArabicDigits,
        );
        return Card(
          color: log.isLastTenNights
              ? ext.goldContainer.withValues(alpha: 0.3)
              : null,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'يوم $dayLabel رمضان${log.isOddNight
                            ? ' • ليلة وترية ★'
                            : log.isLastTenNights
                            ? ' • العشر الأواخر'
                            : ''}',
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    Text('${log.completedCount}/4'),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    FilterChip(
                      label: const Text('التراويح'),
                      selected: log.tarawihDone,
                      onSelected: (_) => onToggle(day, 'tarawih'),
                    ),
                    FilterChip(
                      label: const Text('القيام'),
                      selected: log.qiyamDone,
                      onSelected: (_) => onToggle(day, 'qiyam'),
                    ),
                    FilterChip(
                      label: const Text('صدقة اليوم'),
                      selected: log.sadaqahDone,
                      onSelected: (_) => onToggle(day, 'sadaqah'),
                    ),
                    FilterChip(
                      label: const Text('دعاء وإحسان'),
                      selected: log.extraGoodDeed,
                      onSelected: (_) => onToggle(day, 'extra'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/wird_number_formatter.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/calligraphic_widget_entities.dart';
import 'widget_studio_providers.dart';

/// Interactive live preview and full customization section for the two Phase 26
/// transparent calligraphic widgets (Prayer+Clock and Interactive Ayah).
class CalligraphicWidgetStudioSection extends ConsumerStatefulWidget {
  const CalligraphicWidgetStudioSection({super.key});

  @override
  ConsumerState<CalligraphicWidgetStudioSection> createState() =>
      _CalligraphicWidgetStudioSectionState();
}

class _CalligraphicWidgetStudioSectionState
    extends ConsumerState<CalligraphicWidgetStudioSection> {
  late CalligraphicWidgetConfig _draft;
  int _backdropIndex = 0;
  int _previewIndex = 0;
  bool _isApplying = false;

  static const List<({String labelAr, List<Color> colors})>
  _backdrops = <({String labelAr, List<Color> colors})>[
    (labelAr: 'خلفية فاتحة', colors: [Color(0xFFDAD7D2), Color(0xFFC9C5BE)]),
    (labelAr: 'خلفية داكنة', colors: [Color(0xFF0E1719), Color(0xFF1A2A2D)]),
    (labelAr: 'طبيعة زمردية', colors: [Color(0xFF0E4A3E), Color(0xFF287562)]),
  ];

  @override
  void initState() {
    super.initState();
    _draft = ref.read(calligraphicWidgetProvider);
  }

  Future<void> _applyConfig() async {
    setState(() => _isApplying = true);
    final ok = await ref
        .read(calligraphicWidgetProvider.notifier)
        .applyConfig(_draft);
    if (!mounted) return;
    setState(() => _isApplying = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'تم تطبيق إعدادات الويدجت الخطّية وتحديث جميع النسخ المثبّتة.' : 'تم حفظ الإعدادات محلياً (ستُطبّق تلقائياً عند إضافة الويدجت على أندرويد).',
        ),
      ),
    );
  }

  Future<void> _nextAyahPreview(List<CalligraphicAyahSample> items) async {
    setState(() {
      _previewIndex = (_previewIndex + 1) % items.length;
    });
    await ref.read(calligraphicWidgetProvider.notifier).advanceAyahOnDevice();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    final poolAsync = ref.watch(calligraphicAyahPoolProvider);
    final allItems =
        poolAsync.asData?.value ?? CalligraphicAyahSample.fallbackSamples;
    final filteredItems = CalligraphicAyahPool.filterBySource(
      allItems,
      _draft.ayahSource,
    );
    final activeAyah = filteredItems[_previewIndex % filteredItems.length];

    String fmtInt(int n) =>
        WirdNumberFormatter.formatInt(n, useArabicDigits: useArabicDigits);
    String fmtDigits(String s) => WirdNumberFormatter.normalizeDigits(
      s,
      useArabicDigits: useArabicDigits,
    );

    final bgColor = Color(_draft.effectiveBgColorArgb());
    final textColor = Color(_draft.textColorArgb);
    final accentColor = Color(_draft.accentColorArgb);
    final shadows = _draft.textShadowEnabled
        ? <Shadow>[
            Shadow(
              offset: const Offset(0, 1.5),
              blurRadius: 4,
              color: Color(textColor.toARGB32()).computeLuminance() > 0.55
                  ? Colors.black.withValues(alpha: 0.55)
                  : Colors.white.withValues(alpha: 0.45),
            ),
          ]
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const WirdSectionHeader(
          title: 'الويدجت الخطّية الشفافة (الصلاة والآية)',
        ),
        // Backdrop switcher + live previews for BOTH new widgets
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: _backdrops[_backdropIndex].colors,
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  for (var i = 0; i < _backdrops.length; i++)
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(_backdrops[i].labelAr),
                      selected: _backdropIndex == i,
                      onSelected: (_) => setState(() => _backdropIndex = i),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              // 1) Live Calligraphic Prayer + Clock preview
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(
                  _draft.paddingDp.toDouble().clamp(4, 24),
                ),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(
                    _draft.cornerRadiusDp.toDouble(),
                  ),
                  border: _draft.opacity > 0.04 && _draft.opacity < 0.90
                      ? Border.all(color: Colors.white.withValues(alpha: 0.28))
                      : null,
                ),
                child: _CalligraphicPrayerPreview(
                  config: _draft,
                  textColor: textColor,
                  accentColor: accentColor,
                  shadows: shadows,
                  fmtDigits: fmtDigits,
                  useArabicDigits: useArabicDigits,
                ),
              ),
              const SizedBox(height: 12),
              // 2) Live Calligraphic Interactive Ayah preview
              InkWell(
                borderRadius: BorderRadius.circular(
                  _draft.cornerRadiusDp.toDouble(),
                ),
                onTap: () => _nextAyahPreview(filteredItems),
                child: Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(
                    _draft.paddingDp.toDouble().clamp(4, 24),
                  ),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(
                      _draft.cornerRadiusDp.toDouble(),
                    ),
                    border: _draft.opacity > 0.04 && _draft.opacity < 0.90
                        ? Border.all(
                            color: Colors.white.withValues(alpha: 0.28),
                          )
                        : null,
                  ),
                  child: _CalligraphicAyahPreview(
                    ayah: activeAyah,
                    scale: _draft.scale,
                    textColor: textColor,
                    accentColor: accentColor,
                    shadows: shadows,
                    fmtDigits: fmtDigits,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text('النمط (Style Presets)', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in CalligraphicWidgetConfig.presets)
              ChoiceChip(
                label: Text(preset.labelAr),
                selected: _draft.presetId == preset.id,
                onSelected: (_) => setState(
                  () => _draft = preset.config.copyWith(
                    ayahInterval: _draft.ayahInterval,
                    ayahSource: _draft.ayahSource,
                    ayahTapAction: _draft.ayahTapAction,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _RowValue(
                  label: 'شفافية الخلفية',
                  value: '${fmtInt(_draft.opacityPercent)}%',
                ),
                Slider(
                  value: _draft.opacity,
                  divisions: 20,
                  onChanged: (v) => setState(
                    () => _draft = _draft.copyWith(
                      presetId: 'custom',
                      opacity: v,
                    ),
                  ),
                ),
                _RowValue(
                  label: 'مقياس الخط والعناصر',
                  value: '${fmtInt(_draft.scalePercent)}%',
                ),
                Slider(
                  value: _draft.scale,
                  min: 0.70,
                  max: 1.40,
                  divisions: 14,
                  onChanged: (v) =>
                      setState(() => _draft = _draft.copyWith(scale: v)),
                ),
                _RowValue(
                  label: 'الهوامش الداخلية (Padding)',
                  value: '${fmtInt(_draft.paddingDp)} dp',
                ),
                Slider(
                  value: _draft.paddingDp.toDouble(),
                  max: 32,
                  divisions: 16,
                  onChanged: (v) => setState(
                    () => _draft = _draft.copyWith(paddingDp: v.round()),
                  ),
                ),
                const Divider(),
                const SizedBox(height: 6),
                Text('لون النص والخطوط', style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final swatch
                        in CalligraphicWidgetConfig.textColorSwatches)
                      ChoiceChip(
                        avatar: CircleAvatar(
                          radius: 8,
                          backgroundColor: Color(swatch.argb),
                        ),
                        label: Text(swatch.labelAr),
                        selected: _draft.textColorArgb == swatch.argb,
                        onSelected: (_) => setState(
                          () => _draft = _draft.copyWith(
                            presetId: 'custom',
                            textColorArgb: swatch.argb,
                            accentColorArgb: swatch.argb,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('ظل ناعم للنص'),
                  subtitle: const Text(
                    'يحسّن الوضوح فوق الخلفيات الملونة والصور.',
                  ),
                  value: _draft.textShadowEnabled,
                  onChanged: (v) => setState(
                    () => _draft = _draft.copyWith(textShadowEnabled: v),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'إعدادات ويدجت الآية التفاعلية',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 10),
                Text(
                  'الفاصل الزمني للتغيير التلقائي',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final interval in CalligraphicAyahInterval.values)
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(interval.labelAr),
                        selected: _draft.ayahInterval == interval,
                        onSelected: (_) => setState(
                          () =>
                              _draft = _draft.copyWith(ayahInterval: interval),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('مصدر الآيات', style: theme.textTheme.bodySmall),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final source in CalligraphicAyahSource.values)
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(source.labelAr),
                        selected: _draft.ayahSource == source,
                        onSelected: (_) => setState(() {
                          _draft = _draft.copyWith(ayahSource: source);
                          _previewIndex = 0;
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('عند الضغط على الويدجت', style: theme.textTheme.bodySmall),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final action in CalligraphicAyahTapAction.values)
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(action.labelAr),
                        selected: _draft.ayahTapAction == action,
                        onSelected: (_) => setState(
                          () => _draft = _draft.copyWith(ayahTapAction: action),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _nextAyahPreview(filteredItems),
                    icon: const Icon(Icons.auto_awesome_rounded),
                    label: const Text('تغيير الآية الآن (معاينة)'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _isApplying ? null : _applyConfig,
            icon: _isApplying
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.done_all_rounded),
            label: const Text('تطبيق على الويدجت الخطّية'),
          ),
        ),
      ],
    );
  }
}

class _CalligraphicPrayerPreview extends StatelessWidget {
  const _CalligraphicPrayerPreview({
    required this.config,
    required this.textColor,
    required this.accentColor,
    required this.shadows,
    required this.fmtDigits,
    required this.useArabicDigits,
  });

  final CalligraphicWidgetConfig config;
  final Color textColor;
  final Color accentColor;
  final List<Shadow>? shadows;
  final String Function(String s) fmtDigits;
  final bool useArabicDigits;

  @override
  Widget build(BuildContext context) {
    final s = config.scale.clamp(0.75, 1.25);
    final muted = textColor.withValues(alpha: 0.78);
    const prayers = <(String, String)>[
      ('الفجر', '06:37'),
      ('الشروق', '08:09'),
      ('الظهر', '13:01'),
      ('العصر', '15:35'),
      ('المغرب', '17:57'),
      ('العشاء', '19:20'),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Header strictly LTR: Clock LEFT, Calligraphic Weekday RIGHT
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            children: [
              Text(
                fmtDigits('13:07'),
                style: TextStyle(
                  fontFamily: useArabicDigits ? null : 'BebasNeue',
                  fontSize: 38 * s,
                  fontWeight: FontWeight.w700,
                  height: 0.95,
                  color: textColor,
                  shadows: shadows,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const Spacer(),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'الثُّلَاثَاءُ',
                    style: TextStyle(
                      fontFamily: 'ArefRuqaa',
                      fontSize: 30 * s,
                      color: textColor,
                      shadows: shadows,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        // 6 prayers horizontally RTL
        Row(
          children: [
            for (var i = 0; i < prayers.length; i++)
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    children: [
                      Text(
                        prayers[i].$1,
                        style: TextStyle(
                          fontSize: 10 * s,
                          color: i == 2 ? textColor : muted,
                          fontWeight: i == 2
                              ? FontWeight.w700
                              : FontWeight.w500,
                          shadows: shadows,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: i == 2 ? 6 : 2,
                          vertical: 1.5,
                        ),
                        decoration: i == 2
                            ? BoxDecoration(
                                color: textColor.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: textColor.withValues(alpha: 0.55),
                                ),
                              )
                            : null,
                        child: Text(
                          fmtDigits(prayers[i].$2),
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            fontSize: 10.5 * s,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                            shadows: shadows,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: LinearProgressIndicator(
              value: 0.42,
              minHeight: 4,
              color: accentColor,
              backgroundColor: textColor.withValues(alpha: 0.25),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: FittedBox(
                alignment: AlignmentDirectional.centerStart,
                fit: BoxFit.scaleDown,
                child: Text(
                  fmtDigits('الثلاثاء | 29 ديسمبر 2026 | 20 رجب 1448'),
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 9.5 * s,
                    color: muted,
                    shadows: shadows,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              fmtDigits('الإقامة -06:22'),
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontSize: 9.5 * s,
                fontWeight: FontWeight.w700,
                color: textColor,
                shadows: shadows,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CalligraphicAyahPreview extends StatelessWidget {
  const _CalligraphicAyahPreview({
    required this.ayah,
    required this.scale,
    required this.textColor,
    required this.accentColor,
    required this.shadows,
    required this.fmtDigits,
  });

  final CalligraphicAyahSample ayah;
  final double scale;
  final Color textColor;
  final Color accentColor;
  final List<Shadow>? shadows;
  final String Function(String s) fmtDigits;

  @override
  Widget build(BuildContext context) {
    final s = scale.clamp(0.75, 1.25);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '﴿ ${ayah.textUthmani} ﴾',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppConstants.quranFontFamily,
            fontSize: 17 * s,
            height: 1.8,
            color: textColor,
            shadows: shadows,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                ayah.surahNameAr,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'ArefRuqaa',
                  fontSize: 17 * s,
                  color: textColor,
                  shadows: shadows,
                ),
              ),
            ),
            const SizedBox(width: 8),
            CustomPaint(
              size: Size.square(26 * s),
              painter: _RosetteMedallionPainter(color: accentColor),
              child: SizedBox(
                width: 26 * s,
                height: 26 * s,
                child: Center(
                  child: Text(
                    fmtDigits('${ayah.ayahNumber}'),
                    style: TextStyle(
                      fontSize: (ayah.ayahNumber >= 100 ? 8 : 9.5) * s,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RosetteMedallionPainter extends CustomPainter {
  const _RosetteMedallionPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final radius = size.shortestSide / 2 - 1.5;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = color;

    final path = Path();
    const steps = 32;
    for (var i = 0; i <= steps; i++) {
      final angle = (i / steps) * 2 * math.pi;
      final r = radius * (1 + 0.1 * math.cos(angle * 8));
      final x = cx + r * math.cos(angle);
      final y = cy + r * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
    canvas.drawCircle(Offset(cx, cy), radius * 0.76, paint);
  }

  @override
  bool shouldRepaint(_RosetteMedallionPainter old) => old.color != color;
}

class _RowValue extends StatelessWidget {
  const _RowValue({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(child: Text(label, style: theme.textTheme.titleSmall)),
        Text(
          value,
          textDirection: TextDirection.ltr,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

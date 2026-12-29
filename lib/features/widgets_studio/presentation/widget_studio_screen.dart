import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/widget_style_entities.dart';
import 'calligraphic_widget_section.dart';
import 'widget_studio_providers.dart';

/// Interactive Widget Customization Studio letting users tune background color,
/// transparency (`0%..100%`), text color, accent color, and corner radius with
/// a live simulated home-screen wallpaper preview across all 6 widgets.
class WidgetStudioScreen extends ConsumerStatefulWidget {
  const WidgetStudioScreen({super.key});

  @override
  ConsumerState<WidgetStudioScreen> createState() => _WidgetStudioScreenState();
}

class _WidgetStudioScreenState extends ConsumerState<WidgetStudioScreen> {
  late WidgetStyleConfig _draft;
  int _wallpaperIndex = 0;
  int _previewTab = 0;
  bool _isApplying = false;

  static const List<List<Color>> _wallpapers = <List<Color>>[
    <Color>[Color(0xFF0A3A31), Color(0xFF176657), Color(0xFF2B8C74)],
    <Color>[Color(0xFF0D1429), Color(0xFF1E2B57), Color(0xFF42548E)],
    <Color>[Color(0xFFD5C3A5), Color(0xFFAD8B63), Color(0xFF6B533B)],
  ];

  static const List<int> _bgSwatches = <int>[
    0xFFFAF8F4,
    0xFFFFFFFF,
    0xFFF6EFE2,
    0xFF101E1A,
    0xFF000000,
    0xFF0E2940,
    0xFF3E121E,
    0xFF1B2452,
  ];

  static const List<int> _textSwatches = <int>[
    0xFF16231F,
    0xFF2C2217,
    0xFF000000,
    0xFFFFFFFF,
    0xFFEFF5F2,
    0xFFF5EEDB,
  ];

  static const List<int> _accentSwatches = <int>[
    0xFF0F5C4A,
    0xFF6CD1B2,
    0xFFE3BE62,
    0xFFB88F42,
    0xFF144E78,
    0xFF7CC4F2,
    0xFF7A2438,
    0xFFE699A8,
  ];

  @override
  void initState() {
    super.initState();
    _draft = ref.read(widgetStyleProvider);
  }

  Future<void> _applyToWidgets() async {
    setState(() => _isApplying = true);
    final ok = await ref.read(widgetStyleProvider.notifier).applyStyle(_draft);
    await syncExtraWidgetsFromWidgetRef(ref);
    if (!mounted) {
      return;
    }
    setState(() => _isApplying = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'تم تطبيق المظهر وتحديث جميع الويدجت بنجاح.'
              : 'تم حفظ التخصيص محلياً (سيظهر عند إضافة ويدجت على أندرويد).',
        ),
      ),
    );
  }

  Future<void> _resetDefaults() async {
    await ref.read(widgetStyleProvider.notifier).resetToSystemDefault();
    if (!mounted) {
      return;
    }
    setState(() => _draft = ref.read(widgetStyleProvider));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تمت استعادة مظهر الويدجت الافتراضي.')),
    );
  }

  Future<void> _openRgbPicker({
    required String title,
    required int currentArgb,
    required ValueChanged<int> onPicked,
  }) async {
    final initial = Color(currentArgb | 0xFF000000);
    var r = (initial.r * 255).round();
    var g = (initial.g * 255).round();
    var b = (initial.b * 255).round();

    final picked = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final color = Color.fromARGB(255, r, g, b);
            final hex =
                '#${r.toRadixString(16).padLeft(2, '0')}${g.toRadixString(16).padLeft(2, '0')}${b.toRadixString(16).padLeft(2, '0')}'
                    .toUpperCase();
            return AlertDialog(
              title: Text(title),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      height: 52,
                      width: double.infinity,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                      child: Text(
                        hex,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: color.computeLuminance() > 0.45
                              ? Colors.black
                              : Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _RgbSlider(
                      label: 'أحمر (R)',
                      value: r,
                      activeColor: Colors.redAccent,
                      onChanged: (v) => setDialogState(() => r = v),
                    ),
                    _RgbSlider(
                      label: 'أخضر (G)',
                      value: g,
                      activeColor: Colors.green,
                      onChanged: (v) => setDialogState(() => g = v),
                    ),
                    _RgbSlider(
                      label: 'أزرق (B)',
                      value: b,
                      activeColor: Colors.blueAccent,
                      onChanged: (v) => setDialogState(() => b = v),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('إلغاء'),
                ),
                FilledButton(
                  onPressed: () =>
                      Navigator.of(dialogContext)
                          .pop(0xFF000000 | (r << 16) | (g << 8) | b),
                  child: const Text('اختيار'),
                ),
              ],
            );
          },
        );
      },
    );

    if (picked != null && mounted) {
      onPicked(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    final opacityPct = ArabicNormalizer.formatNumber(
      _draft.opacityPercent,
      useArabicDigits: useArabicDigits,
    );
    final radiusText = ArabicNormalizer.formatNumber(
      _draft.cornerRadiusDp,
      useArabicDigits: useArabicDigits,
    );

    final bgColor = Color(_draft.effectiveBgColorArgb());
    final textColor = Color(_draft.textColorArgb);
    final subTextColor = Color(_draft.secondaryTextColorArgb());
    final accentColor = Color(_draft.accentColorArgb);
    final borderColor = _draft.opacity <= 0.03
        ? Colors.transparent
        : accentColor.withValues(
            alpha: (_draft.opacity * 0.35).clamp(0.08, 0.45),
          );

    return Scaffold(
      appBar: AppBar(
        title: const Text('استوديو تخصيص الويدجت'),
        actions: [
          IconButton(
            tooltip: 'استعادة الافتراضي',
            onPressed: _resetDefaults,
            icon: const Icon(Icons.restore_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        children: [
          const WirdSectionHeader(title: 'معاينة حية فوق خلفية الهاتف'),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: _wallpapers[_wallpaperIndex],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    for (var i = 0; i < 4; i++)
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(switch (i) {
                          0 => 'الصلاة',
                          1 => 'آية اليوم',
                          2 => 'الأذكار',
                          _ => 'الختمة',
                        }),
                        selected: _previewTab == i,
                        onSelected: (_) => setState(() => _previewTab = i),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(
                      _draft.cornerRadiusDp.toDouble(),
                    ),
                    border: Border.all(color: borderColor, width: 1.2),
                  ),
                  child: _PreviewWidgetContent(
                    tab: _previewTab,
                    config: _draft,
                    useArabicDigits: useArabicDigits,
                    textColor: textColor,
                    subTextColor: subTextColor,
                    accentColor: accentColor,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (var i = 0; i < _wallpapers.length; i++)
                      InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => setState(() => _wallpaperIndex = i),
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(colors: _wallpapers[i]),
                            border: Border.all(
                              color: _wallpaperIndex == i
                                  ? Colors.white
                                  : Colors.white38,
                              width: _wallpaperIndex == i ? 2.5 : 1,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const WirdSectionHeader(title: 'قوالب جاهزة'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final preset in WidgetStyleConfig.presets)
                ChoiceChip(
                  avatar: CircleAvatar(
                    radius: 8,
                    backgroundColor: Color(preset.config.accentColorArgb),
                  ),
                  label: Text(preset.labelAr),
                  selected: _draft.presetId == preset.id,
                  onSelected: (_) => setState(() => _draft = preset.config),
                ),
            ],
          ),
          const SizedBox(height: 18),
          const WirdSectionHeader(title: 'الألوان والشفافية'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _LabelValueRow(
                    label: 'درجة الشفافية / التعتيم',
                    value: '$opacityPct%',
                  ),
                  Slider(
                    value: _draft.opacity,
                    divisions: 20,
                    onChanged: (v) => setState(
                      () => _draft = _draft.copyWith(
                        presetId: 'custom',
                        useSystemDefault: false,
                        opacity: v,
                      ),
                    ),
                  ),
                  Text(
                    '0% شفاف تماماً • 100% معتم بالكامل (مع بقاء الزوايا دائرية ناعمة).',
                    style: theme.textTheme.bodySmall,
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(),
                  ),
                  _ColorRow(
                    title: 'لون الخلفية',
                    swatches: _bgSwatches,
                    selectedArgb: _draft.bgColorArgb,
                    onSelected: (argb) => setState(
                      () => _draft = _draft.copyWith(
                        presetId: 'custom',
                        useSystemDefault: false,
                        bgColorArgb: argb,
                      ),
                    ),
                    onCustomTap: () => unawaited(
                      _openRgbPicker(
                        title: 'اختيار لون الخلفية',
                        currentArgb: _draft.bgColorArgb,
                        onPicked: (argb) => setState(
                          () => _draft = _draft.copyWith(
                            presetId: 'custom',
                            useSystemDefault: false,
                            bgColorArgb: argb,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(),
                  ),
                  _ColorRow(
                    title: 'لون النص',
                    swatches: _textSwatches,
                    selectedArgb: _draft.textColorArgb,
                    onSelected: (argb) => setState(
                      () => _draft = _draft.copyWith(
                        presetId: 'custom',
                        useSystemDefault: false,
                        textColorArgb: argb,
                      ),
                    ),
                    onCustomTap: () => unawaited(
                      _openRgbPicker(
                        title: 'اختيار لون النص',
                        currentArgb: _draft.textColorArgb,
                        onPicked: (argb) => setState(
                          () => _draft = _draft.copyWith(
                            presetId: 'custom',
                            useSystemDefault: false,
                            textColorArgb: argb,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(),
                  ),
                  _ColorRow(
                    title: 'لون التمييز',
                    swatches: _accentSwatches,
                    selectedArgb: _draft.accentColorArgb,
                    onSelected: (argb) => setState(
                      () => _draft = _draft.copyWith(
                        presetId: 'custom',
                        useSystemDefault: false,
                        accentColorArgb: argb,
                      ),
                    ),
                    onCustomTap: () => unawaited(
                      _openRgbPicker(
                        title: 'اختيار لون التمييز',
                        currentArgb: _draft.accentColorArgb,
                        onPicked: (argb) => setState(
                          () => _draft = _draft.copyWith(
                            presetId: 'custom',
                            useSystemDefault: false,
                            accentColorArgb: argb,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(),
                  ),
                  _LabelValueRow(
                    label: 'استدارة الزوايا',
                    value: '$radiusText dp',
                  ),
                  Slider(
                    value: _draft.cornerRadiusDp.toDouble(),
                    min: 8,
                    max: 28,
                    divisions: 10,
                    onChanged: (v) => setState(
                      () => _draft = _draft.copyWith(
                        presetId: 'custom',
                        useSystemDefault: false,
                        cornerRadiusDp: v.round(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const WirdSectionHeader(title: 'حجم الخط والعناصر الاختيارية'),
          Card(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('حجم خط الويدجت', style: theme.textTheme.titleSmall),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<WidgetFontSize>(
                          segments: [
                            for (final size in WidgetFontSize.values)
                              ButtonSegment<WidgetFontSize>(
                                value: size,
                                label: Text(size.labelAr),
                              ),
                          ],
                          selected: {_draft.fontSize},
                          onSelectionChanged: (sel) => setState(
                            () => _draft = _draft.copyWith(fontSize: sel.first),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  title: const Text('إظهار التاريخ الهجري'),
                  value: _draft.showHijriDate,
                  onChanged: (v) => setState(
                    () => _draft = _draft.copyWith(showHijriDate: v),
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  title: const Text('إظهار اسم المدينة'),
                  value: _draft.showCityName,
                  onChanged: (v) =>
                      setState(() => _draft = _draft.copyWith(showCityName: v)),
                ),
                const Divider(),
                SwitchListTile(
                  title: const Text('إظهار العد التنازلي'),
                  value: _draft.showCountdown,
                  onChanged: (v) => setState(
                    () => _draft = _draft.copyWith(showCountdown: v),
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  title: const Text('إظهار الذكر اليومي'),
                  value: _draft.showDailyDhikr,
                  onChanged: (v) => setState(
                    () => _draft = _draft.copyWith(showDailyDhikr: v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _isApplying ? null : _applyToWidgets,
              icon: _isApplying
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.widgets_rounded),
              label: const Text('تطبيق على الويدجت'),
            ),
          ),
          const SizedBox(height: 22),
          const CalligraphicWidgetStudioSection(),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'الويدجت المتوفرة لإضافتها من الشاشة الرئيسية لهاتفك (8 ويدجت):\n'
                '• المواقيت والساعة الخطّية (شفاف) • الآية الخطّية التفاعلية (شفاف)\n'
                '• الصلاة القادمة (مدمج) • مواقيت اليوم والتاريخ (موسّع)\n'
                '• آية اليوم • أذكار متجددة • التقويم الهجري والمناسبة • تقدم الختمة اليومية',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewWidgetContent extends StatelessWidget {
  const _PreviewWidgetContent({
    required this.tab,
    required this.config,
    required this.useArabicDigits,
    required this.textColor,
    required this.subTextColor,
    required this.accentColor,
  });

  final int tab;
  final WidgetStyleConfig config;
  final bool useArabicDigits;
  final Color textColor;
  final Color subTextColor;
  final Color accentColor;

  String _fmt(String s) => useArabicDigits
      ? ArabicNormalizer.toArabicDigits(s)
      : ArabicNormalizer.toWesternDigits(s);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scale = config.fontSize.scale;
    return switch (tab) {
      0 => Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (config.showCityName)
                  Text(
                    'الجزائر العاصمة',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: subTextColor,
                      fontSize: 12 * scale,
                    ),
                  ),
                Text(
                  'المغرب',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: textColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 16 * scale,
                  ),
                ),
                if (config.showHijriDate)
                  Text(
                    _fmt('18 رجب 1448 هـ'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: subTextColor,
                      fontSize: 10.5 * scale,
                    ),
                  ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (config.showCountdown)
                Text(
                  _fmt('01:24:15'),
                  textDirection: TextDirection.ltr,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 16 * scale,
                  ),
                ),
              Text(
                _fmt('18:12'),
                textDirection: TextDirection.ltr,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: subTextColor,
                  fontSize: 11 * scale,
                ),
              ),
            ],
          ),
        ],
      ),
      1 => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _fmt('آية اليوم • الشرح: 5'),
            style: theme.textTheme.labelSmall?.copyWith(
              color: accentColor,
              fontWeight: FontWeight.w700,
              fontSize: 11 * scale,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '﴿ فَإِنَّ مَعَ الْعُسْرِ يُسْرًا ﴾',
            style: TextStyle(
              fontFamily: AppConstants.quranFontFamily,
              fontSize: 19 * scale,
              color: textColor,
              height: 1.8,
            ),
          ),
        ],
      ),
      2 => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  config.showDailyDhikr ? 'أذكار متجددة • تسبيح' : 'الأذكار',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 11 * scale,
                  ),
                ),
              ),
              Icon(Icons.refresh_rounded, color: accentColor, size: 18),
            ],
          ),
          if (config.showDailyDhikr) ...[
            const SizedBox(height: 4),
            Text(
              'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ',
              style: theme.textTheme.titleSmall?.copyWith(
                color: textColor,
                fontSize: 14 * scale,
              ),
            ),
          ] else ...[
            const SizedBox(height: 4),
            Text(
              'تم إخفاء نص الذكر اليومي',
              style: theme.textTheme.bodySmall?.copyWith(color: subTextColor),
            ),
          ],
        ],
      ),
      _ => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'تقدم الختمة اليومية',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 11 * scale,
                  ),
                ),
              ),
              Text(
                _fmt('42%'),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: accentColor,
                  fontSize: 14 * scale,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: 0.42,
              minHeight: 8,
              color: accentColor,
              backgroundColor: subTextColor.withValues(alpha: 0.25),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _fmt('ورد اليوم: ص 253 - 272'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: textColor,
              fontSize: 12 * scale,
            ),
          ),
        ],
      ),
    };
  }
}

class _LabelValueRow extends StatelessWidget {
  const _LabelValueRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(child: Text(label, style: theme.textTheme.titleSmall)),
        const SizedBox(width: 8),
        Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ],
    );
  }
}

class _ColorRow extends StatelessWidget {
  const _ColorRow({
    required this.title,
    required this.swatches,
    required this.selectedArgb,
    required this.onSelected,
    required this.onCustomTap,
  });

  final String title;
  final List<int> swatches;
  final int selectedArgb;
  final ValueChanged<int> onSelected;
  final VoidCallback onCustomTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
            TextButton.icon(
              onPressed: onCustomTap,
              icon: const Icon(Icons.colorize_rounded, size: 16),
              label: const Text('مخصص'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final argb in swatches)
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => onSelected(argb),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(argb),
                    border: Border.all(
                      color: (selectedArgb | 0xFF000000) == (argb | 0xFF000000)
                          ? theme.colorScheme.primary
                          : theme.colorScheme.outlineVariant,
                      width: (selectedArgb | 0xFF000000) == (argb | 0xFF000000)
                          ? 3
                          : 1,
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

class _RgbSlider extends StatelessWidget {
  const _RgbSlider({
    required this.label,
    required this.value,
    required this.activeColor,
    required this.onChanged,
  });

  final String label;
  final int value;
  final Color activeColor;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 68,
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        Expanded(
          child: Slider(
            value: value.toDouble(),
            max: 255,
            activeColor: activeColor,
            onChanged: (v) => onChanged(v.round()),
          ),
        ),
        SizedBox(
          width: 30,
          child: Text(
            '$value',
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
      ],
    );
  }
}

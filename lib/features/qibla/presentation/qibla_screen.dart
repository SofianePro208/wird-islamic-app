import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/utils/wird_haptics.dart';
import '../../prayer_times/presentation/city_picker_sheet.dart';
import '../../prayer_times/presentation/prayer_providers.dart';
import '../domain/qibla_entities.dart';
import '../domain/qibla_math.dart';
import 'qibla_compass_painter.dart';
import 'qibla_no_sensor_view.dart';
import 'qibla_providers.dart';

/// Full-featured RTL Qibla compass screen with NOAA WMM2025 declination
/// correction, vector smoothing, interference/calibration figure-8 banner,
/// alignment haptics (±2°), lifecycle sensor pause/resume, and no-sensor fallback.
class QiblaScreen extends ConsumerStatefulWidget {
  const QiblaScreen({super.key});

  @override
  ConsumerState<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends ConsumerState<QiblaScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = ref.read(qiblaCompassProvider.notifier);
    switch (state) {
      case AppLifecycleState.resumed:
        controller.resumeListening();
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        controller.pauseListening();
    }
  }

  Future<void> _selectManualCity() async {
    final city = await showCityPickerSheet(context);
    if (city == null || !mounted) {
      return;
    }
    final failure = await ref
        .read(prayerTimesProvider.notifier)
        .selectManualCity(city);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          failure?.message ?? 'تم تحديث موقع القبلة إلى: ${city.nameAr}',
        ),
      ),
    );
  }

  Future<void> _detectGps() async {
    final failure = await ref
        .read(prayerTimesProvider.notifier)
        .detectGpsLocation();
    if (!mounted) {
      return;
    }
    if (failure != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message)));
    } else {
      final city = ref.read(prayerTimesProvider).settings.location.cityNameAr;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم تحديث الإحداثيات عبر GPS: $city')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final state = ref.watch(qiblaCompassProvider);
    final prayerState = ref.watch(prayerTimesProvider);
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );

    // Fire gentle haptic feedback strictly on entering ±2° alignment window.
    ref.listen<int>(qiblaCompassProvider.select((s) => s.hapticTriggerCount), (
      previous,
      next,
    ) {
      if (previous != null && next > previous) {
        final hapticsEnabled = ref.read(userPreferencesProvider).hapticsEnabled;
        unawaited(WirdHaptics.qiblaAligned(enabled: hapticsEnabled));
      }
    });

    final info = state.info;
    final location = prayerState.settings.location;
    final bearingLabel = _formatDeg(
      info.bearingTrueDegrees,
      useArabicDigits: useArabicDigits,
    );
    final distanceLabel =
        '${ArabicNormalizer.formatNumber(info.distanceKmRounded, useArabicDigits: useArabicDigits)} كم';
    final declinationDirection = info.declinationDegrees >= 0 ? 'شرق' : 'غرب';
    final declinationLabel =
        '${_formatDeg(info.declinationDegrees.abs(), useArabicDigits: useArabicDigits)} $declinationDirection';
    final cardinal = QiblaMath.cardinalLabelAr(info.bearingTrueDegrees);

    return Scaffold(
      appBar: AppBar(
        title: const Text('اتجاه القبلة'),
        actions: [
          IconButton(
            tooltip: 'تحديد الموقع عبر GPS',
            onPressed: prayerState.isLocating ? null : _detectGps,
            icon: prayerState.isLocating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location_rounded),
          ),
          IconButton(
            tooltip: 'أقرب المساجد',
            onPressed: () async {
              final loc = prayerState.settings.location;
              final ok = await ref
                  .read(wirdPlatformBridgeProvider)
                  .openNearbyMosques(
                    latitude: loc.latitude,
                    longitude: loc.longitude,
                  );
              if (!ok && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'تعذّر فتح تطبيق الخرائط على هذا الجهاز. تحقّق من تثبيت تطبيق خرائط ثم حاول مجدداً.',
                    ),
                  ),
                );
              }
            },
            icon: const Icon(Icons.mosque_outlined),
          ),
          IconButton(
            tooltip: 'اختيار مدينة يدوياً',
            onPressed: _selectManualCity,
            icon: const Icon(Icons.location_city_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          _LocationHeaderCard(
            cityName: location.countryAr.isNotEmpty
                ? '${location.cityNameAr}، ${location.countryAr}'
                : location.cityNameAr,
            sourceLabel: location.source.labelAr,
            cardinalLabel: cardinal,
            onPickCity: _selectManualCity,
          ),
          if (state.needsCalibrationWarning) ...[
            const SizedBox(height: 12),
            _CalibrationWarningCard(
              isInterference: state.isMagneticInterference,
              fieldStrengthUt: state.fieldStrengthUt,
              useArabicDigits: useArabicDigits,
            ),
          ],
          const SizedBox(height: 18),
          if (state.isCheckingSensor)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 14),
                    Text('جاري فحص حساس البوصلة...'),
                  ],
                ),
              ),
            )
          else if (state.hasSensorFailure)
            QiblaNoSensorView(
              state: state,
              useArabicDigits: useArabicDigits,
              onRetry: () => unawaited(
                ref.read(qiblaCompassProvider.notifier).retrySensor(),
              ),
            )
          else ...[
            _LiveCompassSection(
              state: state,
              useArabicDigits: useArabicDigits,
              ext: ext,
            ),
          ],
          const SizedBox(height: 18),
          _MetricsGrid(
            bearingLabel: bearingLabel,
            distanceLabel: distanceLabel,
            declinationLabel: declinationLabel,
            calibrationLabel: state.hasSensorFailure
                ? 'غير متاح'
                : state.calibration.labelAr,
            hasWarning: state.needsCalibrationWarning,
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.tips_and_updates_outlined,
                    size: 20,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'لأدق نتيجة، أمسك الهاتف بشكل أفقي ومستوٍ بعيداً عن '
                      'الأجهزة الكهربائية والمعادن والأغلفة المغناطيسية. '
                      'يُصحَّح الانحراف المغناطيسي تلقائياً وفق نموذج NOAA WMM2025 دون إنترنت.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDeg(double value, {required bool useArabicDigits}) {
    final text = '${value.toStringAsFixed(1)}°';
    return useArabicDigits ? ArabicNormalizer.toArabicDigits(text) : text;
  }
}

class _LocationHeaderCard extends StatelessWidget {
  const _LocationHeaderCard({
    required this.cityName,
    required this.sourceLabel,
    required this.cardinalLabel,
    required this.onPickCity,
  });

  final String cityName;
  final String sourceLabel;
  final String cardinalLabel;
  final VoidCallback onPickCity;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPickCity,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: ext.subtleBadgeSurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.location_on_rounded,
                  color: theme.colorScheme.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cityName,
                      style: theme.textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$sourceLabel • الاتجاه: $cardinalLabel',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CalibrationWarningCard extends StatelessWidget {
  const _CalibrationWarningCard({
    required this.isInterference,
    required this.fieldStrengthUt,
    required this.useArabicDigits,
  });

  final bool isInterference;
  final double? fieldStrengthUt;
  final bool useArabicDigits;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final fieldText = fieldStrengthUt == null
        ? null
        : (useArabicDigits
              ? ArabicNormalizer.toArabicDigits(
                  '${fieldStrengthUt!.toStringAsFixed(0)} µT',
                )
              : '${fieldStrengthUt!.toStringAsFixed(0)} µT');

    final title = isInterference
        ? 'تم رصد تشويش مغناطيسي قريب'
        : 'دقة البوصلة منخفضة — أعد المعايرة';
    final description = isInterference
        ? 'ابتعد عن المعادن أو المغناطيس أو الشواحن، ثم حرّك الهاتف في الهواء '
              'على شكل رقم 8 (∞) عدة مرات.'
        : 'حرّك الهاتف في الهواء بسلاسة على شكل رقم 8 (∞) لتحسين دقة '
              'المستشعر المغناطيسي.';

    return Card(
      color: ext.goldContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: theme.colorScheme.error.withValues(alpha: 0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            _AnimatedFigureEight(
              trackColor: ext.goldAccent.withValues(alpha: 0.35),
              accentColor: theme.colorScheme.error,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(description, style: theme.textTheme.bodySmall),
                  if (fieldText != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'شدة المجال الحالية: $fieldText',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnimatedFigureEight extends StatefulWidget {
  const _AnimatedFigureEight({
    required this.trackColor,
    required this.accentColor,
  });

  final Color trackColor;
  final Color accentColor;

  @override
  State<_AnimatedFigureEight> createState() => _AnimatedFigureEightState();
}

class _AnimatedFigureEightState extends State<_AnimatedFigureEight>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 68,
      height: 44,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            painter: FigureEightCalibrationPainter(
              progress: _controller.value,
              trackColor: widget.trackColor,
              accentColor: widget.accentColor,
            ),
          );
        },
      ),
    );
  }
}

class _LiveCompassSection extends StatelessWidget {
  const _LiveCompassSection({
    required this.state,
    required this.useArabicDigits,
    required this.ext,
  });

  final QiblaCompassState state;
  final bool useArabicDigits;
  final WirdThemeColors ext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heading = state.smoothedHeadingTrueDegrees;
    final delta = state.alignmentDeltaDegrees;
    final isAligned = state.isAligned;
    final alignedColor = theme.brightness == Brightness.dark
        ? const Color(0xFF3CD0A0)
        : const Color(0xFF0B875B);

    final statusText = heading == null || delta == null
        ? 'بانتظار قراءة البوصلة...'
        : isAligned
        ? 'أنت الآن متجه نحو القبلة بدقة'
        : delta > 0
        ? 'أدر الهاتف لليمين ${_formatInt(delta.abs().round())}°'
        : 'أدر الهاتف لليسار ${_formatInt(delta.abs().round())}°';

    final headingText = heading == null
        ? '--°'
        : '${_formatInt(heading.round())}°';

    return Column(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            color: isAligned
                ? alignedColor.withValues(alpha: 0.14)
                : ext.subtleBadgeSurface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isAligned
                  ? alignedColor
                  : theme.colorScheme.primary.withValues(alpha: 0.25),
              width: isAligned ? 1.6 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isAligned ? Icons.check_circle_rounded : Icons.explore_rounded,
                size: 20,
                color: isAligned ? alignedColor : theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  statusText,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: isAligned ? alignedColor : theme.colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Center(
          child: SizedBox(
            width: 268,
            height: 268,
            child: Semantics(
              label: statusText,
              child: CustomPaint(
                painter: QiblaCompassDialPainter(
                  headingTrueDegrees: heading ?? 0,
                  qiblaBearingDegrees: state.info.bearingTrueDegrees,
                  isAligned: isAligned,
                  primaryColor: theme.colorScheme.primary,
                  goldColor: ext.goldAccent,
                  surfaceColor: theme.colorScheme.surface,
                  borderColor: ext.cardBorder,
                  onSurfaceColor: theme.colorScheme.onSurface,
                  mutedColor: theme.colorScheme.onSurfaceVariant,
                  alignedColor: alignedColor,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'اتجاه الهاتف (الشمال الحقيقي): $headingText',
          style: theme.textTheme.bodyMedium?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  String _formatInt(int value) =>
      ArabicNormalizer.formatNumber(value, useArabicDigits: useArabicDigits);
}

class _MetricsGrid extends StatelessWidget {
  const _MetricsGrid({
    required this.bearingLabel,
    required this.distanceLabel,
    required this.declinationLabel,
    required this.calibrationLabel,
    required this.hasWarning,
  });

  final String bearingLabel;
  final String distanceLabel;
  final String declinationLabel;
  final String calibrationLabel;
  final bool hasWarning;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    label: 'زاوية القبلة',
                    value: bearingLabel,
                    icon: Icons.navigation_rounded,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MetricTile(
                    label: 'المسافة إلى الكعبة',
                    value: distanceLabel,
                    icon: Icons.straighten_rounded,
                  ),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(),
            ),
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    label: 'الانحراف المغناطيسي',
                    value: declinationLabel,
                    icon: Icons.public_rounded,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MetricTile(
                    label: 'حالة الحساس',
                    value: calibrationLabel,
                    icon: hasWarning
                        ? Icons.warning_amber_rounded
                        : Icons.verified_outlined,
                    valueColor: hasWarning ? theme.colorScheme.error : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.icon,
    this.valueColor,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 15, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(
            color: valueColor ?? theme.colorScheme.onSurface,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

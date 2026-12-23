import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_theme.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../domain/qibla_entities.dart';
import '../domain/qibla_math.dart';
import 'qibla_compass_painter.dart';

/// Graceful fallback UI displayed when a device lacks a magnetometer, denies
/// sensor access, or encounters a hardware sensor error.
class QiblaNoSensorView extends StatelessWidget {
  const QiblaNoSensorView({
    super.key,
    required this.state,
    required this.useArabicDigits,
    required this.onRetry,
  });

  final QiblaCompassState state;
  final bool useArabicDigits;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final info = state.info;
    final bearingStr = _formatDecimal(
      info.bearingTrueDegrees,
      useArabicDigits: useArabicDigits,
    );
    final magBearingStr = _formatDecimal(
      info.bearingMagneticDegrees,
      useArabicDigits: useArabicDigits,
    );
    final cardinal = QiblaMath.cardinalLabelAr(info.bearingTrueDegrees);

    final reasonTitle = switch (state.availability) {
      QiblaSensorAvailability.permissionDenied => 'تم رفض صلاحية الحساس',
      QiblaSensorAvailability.permissionRequired =>
        'يلزم السماح بالوصول إلى الحساس',
      QiblaSensorAvailability.unsupported =>
        'البوصلة الحية غير مدعومة على هذا الجهاز',
      _ => 'لا يتوفر مستشعر بوصلة مغناطيسية',
    };

    final reasonBody =
        state.sensorErrorMessage ??
        'يعمل التطبيق بكامل دقته دون تعطل. استخدم المخطط المرجعي أدناه '
            'لتحديد القبلة بالنسبة للشمال الحقيقي ($bearingStr° باتجاه $cardinal).';

    return Column(
      children: [
        Card(
          color: ext.goldContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: ext.goldAccent.withValues(alpha: 0.4)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.explore_off_outlined,
                  color: ext.goldAccent,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(reasonTitle, style: theme.textTheme.titleSmall),
                      const SizedBox(height: 4),
                      Text(reasonBody, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: SizedBox(
            width: 248,
            height: 248,
            child: CustomPaint(
              painter: QiblaCompassDialPainter(
                headingTrueDegrees: 0,
                qiblaBearingDegrees: info.bearingTrueDegrees,
                isAligned: false,
                isStaticNorthUp: true,
                primaryColor: theme.colorScheme.primary,
                goldColor: ext.goldAccent,
                surfaceColor: theme.colorScheme.surface,
                borderColor: ext.cardBorder,
                onSurfaceColor: theme.colorScheme.onSurface,
                mutedColor: theme.colorScheme.onSurfaceVariant,
                alignedColor: theme.colorScheme.primary,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: ext.subtleBadgeSurface,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            'المرجع: الشمال الحقيقي أعلى الدائرة (ش)',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('دليل التوجيه اليدوي', style: theme.textTheme.titleSmall),
                const SizedBox(height: 6),
                Text(
                  '• من الشمال الحقيقي (النجم القطبي أو الخرائط): '
                  'اتجه بزاوية $bearingStr° مع عقارب الساعة ($cardinal).',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 4),
                Text(
                  '• باستخدام بوصلة مغناطيسية تقليدية: '
                  'اتجه نحو $magBearingStr° بعد احتساب الانحراف المغناطيسي المحلي.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('إعادة فحص الحساس'),
        ),
      ],
    );
  }

  String _formatDecimal(double value, {required bool useArabicDigits}) {
    final fixed = value.toStringAsFixed(1);
    return useArabicDigits ? ArabicNormalizer.toArabicDigits(fixed) : fixed;
  }
}

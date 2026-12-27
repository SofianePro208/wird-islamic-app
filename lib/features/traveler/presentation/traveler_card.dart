import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_theme.dart';
import '../domain/traveler_entities.dart';

/// Compact Traveler Mode card embedded in Prayer Times screen displaying
/// Prophetic travel dua, Qasr/Jam' Fiqh summary, and instant GPS refresh.
class TravelerModeCard extends StatelessWidget {
  const TravelerModeCard({
    super.key,
    required this.enabled,
    required this.isLocating,
    required this.onToggle,
    required this.onRefreshGpsAndQibla,
    required this.onOpenQibla,
  });

  final bool enabled;
  final bool isLocating;
  final ValueChanged<bool> onToggle;
  final VoidCallback onRefreshGpsAndQibla;
  final VoidCallback onOpenQibla;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;

    return Card(
      color: enabled ? ext.subtleBadgeSurface : null,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: Icon(
                Icons.flight_takeoff_rounded,
                color: theme.colorScheme.primary,
              ),
              title: Text('وضع المسافر', style: theme.textTheme.titleSmall),
              subtitle: const Text(
                'تمييز الصلوات القابلة للقصر، دعاء السفر، وتحديث GPS الفوري',
              ),
              value: enabled,
              onChanged: onToggle,
            ),
            if (enabled) ...[
              const Divider(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: isLocating ? null : onRefreshGpsAndQibla,
                    icon: const Icon(Icons.my_location_rounded, size: 18),
                    label: const Text('تحديث GPS والمواقيت'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onOpenQibla,
                    icon: const Icon(Icons.explore_outlined, size: 18),
                    label: const Text('القبلة الآن'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '${TravelerModeGuide.travelDuaTitleAr} (${TravelerModeGuide.travelDuaSourceAr})',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: ext.goldAccent,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              SelectableText(
                TravelerModeGuide.travelDuaAr,
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.75),
              ),
              const SizedBox(height: 10),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(
                  'ملخص أحكام القصر والجمع',
                  style: theme.textTheme.titleSmall,
                ),
                children: [
                  for (final rule in TravelerModeGuide.fiqhSummary)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(
                        rule.title,
                        style: theme.textTheme.labelLarge,
                      ),
                      subtitle: Text(rule.body),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

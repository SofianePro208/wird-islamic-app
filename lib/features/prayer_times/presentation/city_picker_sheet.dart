import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_theme.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/prayer_entities.dart';
import 'prayer_providers.dart';

/// Shows the offline searchable city picker (58 Algerian wilayas + world cities).
Future<CityLocation?> showCityPickerSheet(BuildContext context) {
  return showModalBottomSheet<CityLocation>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => const _CityPickerSheet(),
  );
}

class _CityPickerSheet extends ConsumerStatefulWidget {
  const _CityPickerSheet();

  @override
  ConsumerState<_CityPickerSheet> createState() => _CityPickerSheetState();
}

class _CityPickerSheetState extends ConsumerState<_CityPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final citiesAsync = ref.watch(allCitiesProvider);
    final currentLocation = ref.watch(
      prayerTimesProvider.select((s) => s.settings.location),
    );
    final normalizedQuery = ArabicNormalizer.normalizeForSearch(_query);
    final westernQuery = ArabicNormalizer.toWesternDigits(_query.trim());

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'اختر مدينتك (بدون إنترنت)',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'يضم جميع الولايات الجزائرية (58) وأبرز المدن العربية والعالمية.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText:
                          'ابحث باسم الولاية، المدينة، الرقم، أو البلد...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'مسح البحث',
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                      filled: true,
                      fillColor: theme.colorScheme.surfaceContainerLow,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: ext.cardBorder),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: ext.cardBorder),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                    onChanged: (value) => setState(() => _query = value),
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: citiesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => WirdErrorView(
                  message: 'تعذّر تحميل قائمة المدن المحلية.',
                  onAction: () => ref.invalidate(allCitiesProvider),
                ),
                data: (cities) {
                  final filtered = normalizedQuery.isEmpty
                      ? cities
                      : cities
                            .where((city) {
                              final name = ArabicNormalizer.normalizeForSearch(
                                city.nameAr,
                              );
                              final country =
                                  ArabicNormalizer.normalizeForSearch(
                                    city.countryAr,
                                  );
                              return name.contains(normalizedQuery) ||
                                  country.contains(normalizedQuery) ||
                                  (city.code.isNotEmpty &&
                                      city.code.contains(westernQuery));
                            })
                            .toList(growable: false);

                  if (filtered.isEmpty) {
                    return const WirdEmptyView(
                      icon: Icons.location_off_outlined,
                      title: 'لا توجد نتائج مطابقة',
                      subtitle: 'جرّب البحث باسم ولاية جزائرية مثل وهران أو قسنطينة أو رقمها.',
                    );
                  }

                  return ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                    itemCount: filtered.length,
                    separatorBuilder: (context, index) => const Divider(),
                    itemBuilder: (context, index) {
                      final city = filtered[index];
                      final isSelected =
                          city.nameAr == currentLocation.cityNameAr &&
                          city.countryAr == currentLocation.countryAr;
                      return ListTile(
                        leading: Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? theme.colorScheme.primaryContainer
                                : ext.subtleBadgeSurface,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: city.code.isNotEmpty
                              ? Text(
                                  city.code,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                )
                              : Icon(
                                  Icons.location_city_rounded,
                                  size: 18,
                                  color: theme.colorScheme.primary,
                                ),
                        ),
                        title: Text(
                          city.nameAr,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: isSelected
                                ? theme.colorScheme.primary
                                : null,
                          ),
                        ),
                        subtitle: Text(
                          '${city.countryAr} • ${city.timezoneId}',
                          style: theme.textTheme.bodySmall,
                        ),
                        trailing: isSelected
                            ? Icon(
                                Icons.check_circle_rounded,
                                color: theme.colorScheme.primary,
                              )
                            : null,
                        onTap: () => Navigator.of(context).pop(city),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

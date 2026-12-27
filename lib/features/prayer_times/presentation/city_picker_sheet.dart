import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_design_tokens.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/shimmer_box.dart';
import '../../../core/widgets/state_views.dart';
import '../data/world_locations_repository.dart';
import '../domain/prayer_entities.dart';
import '../domain/world_location_entities.dart';
import 'prayer_providers.dart';

/// Shows the 100% offline two-level world location picker covering 250 countries
/// and 5,348 Admin-1 states/provinces (including all 58 audited Algerian wilayas),
/// with Arab filter, Arabic/English search, and direct global state search.
Future<CityLocation?> showCityPickerSheet(BuildContext context) {
  return showModalBottomSheet<CityLocation>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(WirdDesignTokens.sheetRadius),
      ),
    ),
    builder: (_) => const _CityPickerSheet(),
  );
}

enum _CountryScope { all, arab }

class _CityPickerSheet extends ConsumerStatefulWidget {
  const _CityPickerSheet();

  @override
  ConsumerState<_CityPickerSheet> createState() => _CityPickerSheetState();
}

class _CityPickerSheetState extends ConsumerState<_CityPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  _CountryScope _scope = _CountryScope.all;
  bool _globalStateSearch = false;
  WorldCountryEntry? _selectedCountry;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openCountry(WorldCountryEntry country) {
    _searchController.clear();
    setState(() {
      _selectedCountry = country;
      _query = '';
    });
  }

  void _backToCountries() {
    _searchController.clear();
    setState(() {
      _selectedCountry = null;
      _query = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final countriesAsync = ref.watch(worldCountriesProvider);
    final currentLocation = ref.watch(
      prayerTimesProvider.select((s) => s.settings.location),
    );
    final normalizedQuery = ArabicNormalizer.normalizeForSearch(_query)
        .toLowerCase();
    final westernQuery = ArabicNormalizer.toWesternDigits(_query.trim());
    final selectedCountry = _selectedCountry;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      minChildSize: 0.55,
      maxChildSize: 0.96,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (selectedCountry != null) ...[
                        IconButton(
                          tooltip: 'العودة لقائمة الدول',
                          onPressed: _backToCountries,
                          icon: const Icon(Icons.arrow_back_rounded),
                          visualDensity: VisualDensity.compact,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Expanded(
                        child: Text(
                          selectedCountry == null
                              ? 'اختر مدينتك (دول العالم)'
                              : '${selectedCountry.flag} ${selectedCountry.nameAr}',
                          style: theme.textTheme.titleLarge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    selectedCountry == null
                        ? 'بدون إنترنت: 250 دولة وإقليم وأكثر من 5300 ولاية ومحافظة.'
                        : 'اختر الولاية/المحافظة (${selectedCountry.states.length}) • الهيئة المقترحة: ${selectedCountry.suggestedMethod.labelAr}',
                    style: theme.textTheme.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: selectedCountry != null
                          ? 'ابحث باسم الولاية أو الرقم أو بالإنجليزية...'
                          : _globalStateSearch
                          ? 'ابحث مباشرة عن أي ولاية أو مدينة في العالم...'
                          : 'ابحث عن دولة أو ولاية (عربي / إنجليزي)...',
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
                        vertical: 11,
                      ),
                    ),
                    onChanged: (value) => setState(() => _query = value),
                  ),
                  if (selectedCountry == null) ...[
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            label: const Text('الكل'),
                            selected:
                                !_globalStateSearch &&
                                _scope == _CountryScope.all,
                            onSelected: (_) => setState(() {
                              _globalStateSearch = false;
                              _scope = _CountryScope.all;
                            }),
                          ),
                          const SizedBox(width: 6),
                          ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            label: const Text('الدول العربية'),
                            selected:
                                !_globalStateSearch &&
                                _scope == _CountryScope.arab,
                            onSelected: (_) => setState(() {
                              _globalStateSearch = false;
                              _scope = _CountryScope.arab;
                            }),
                          ),
                          const SizedBox(width: 6),
                          FilterChip(
                            visualDensity: VisualDensity.compact,
                            avatar: const Icon(Icons.public_rounded, size: 16),
                            label: const Text('البحث الشامل'),
                            selected: _globalStateSearch,
                            onSelected: (v) =>
                                setState(() => _globalStateSearch = v),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: countriesAsync.when(
                loading: () => const ShimmerListSkeleton(itemCount: 6),
                error: (error, _) => WirdErrorView(
                  message: 'تعذّر تحميل قاعدة دول العالم المحلية.',
                  onAction: () => ref.invalidate(worldCountriesProvider),
                ),
                data: (countries) {
                  // Level 2: States/provinces of the chosen country.
                  if (selectedCountry != null) {
                    final filteredStates = normalizedQuery.isEmpty
                        ? selectedCountry.states
                        : selectedCountry.states
                              .where(
                                (st) => st.matchesNormalized(
                                  normalizedQuery,
                                  westernQuery,
                                ),
                              )
                              .toList(growable: false);
                    if (filteredStates.isEmpty) {
                      return const EmptyStateWidget(
                        icon: Icons.location_off_outlined,
                        title: 'لا توجد ولايات مطابقة',
                        subtitle: 'جرّب البحث باسم آخر بالعربية أو الإنجليزية أو برقم الولاية.',
                      );
                    }
                    return _StatesListView(
                      states: filteredStates,
                      scrollController: scrollController,
                      currentLocation: currentLocation,
                      showCountrySubtitle: false,
                    );
                  }

                  // Global State Search mode across all 5,348 states worldwide.
                  if (_globalStateSearch) {
                    if (normalizedQuery.isEmpty) {
                      return const EmptyStateWidget(
                        icon: Icons.travel_explore_rounded,
                        title: 'البحث الشامل في ولايات العالم',
                        subtitle: 'اكتب اسم أي ولاية أو محافظة بالعربية أو الإنجليزية للوصول إليها فوراً دون المرور بالدولة.',
                      );
                    }
                    final hits = <WorldStateEntry>[];
                    for (final country in countries) {
                      for (final st in country.states) {
                        if (st.matchesNormalized(
                          normalizedQuery,
                          westernQuery,
                        )) {
                          hits.add(st);
                          if (hits.length >= 120) {
                            break;
                          }
                        }
                      }
                      if (hits.length >= 120) {
                        break;
                      }
                    }
                    if (hits.isEmpty) {
                      return const EmptyStateWidget(
                        icon: Icons.location_off_outlined,
                        title: 'لا توجد نتائج مطابقة',
                        subtitle:
                            'تحقّق من الإملاء أو جرّب البحث باسم الدولة أولاً.',
                      );
                    }
                    return _StatesListView(
                      states: hits,
                      scrollController: scrollController,
                      currentLocation: currentLocation,
                      showCountrySubtitle: true,
                    );
                  }

                  // Level 1: Countries list (with Arab filter & Arabic/English search).
                  final scoped = _scope == _CountryScope.arab
                      ? countries.where((c) => c.isArab)
                      : countries;
                  final filteredCountries = normalizedQuery.isEmpty
                      ? scoped.toList(growable: false)
                      : scoped
                            .where((c) => c.matchesNormalized(normalizedQuery))
                            .toList(growable: false);

                  if (filteredCountries.isEmpty) {
                    // Helpful fallback: check direct state matches if user typed a city/state name.
                    final fallbackStates = <WorldStateEntry>[];
                    for (final country in countries) {
                      for (final st in country.states) {
                        if (st.matchesNormalized(
                          normalizedQuery,
                          westernQuery,
                        )) {
                          fallbackStates.add(st);
                          if (fallbackStates.length >= 80) {
                            break;
                          }
                        }
                      }
                      if (fallbackStates.length >= 80) {
                        break;
                      }
                    }
                    if (fallbackStates.isNotEmpty) {
                      return _StatesListView(
                        states: fallbackStates,
                        scrollController: scrollController,
                        currentLocation: currentLocation,
                        showCountrySubtitle: true,
                      );
                    }
                    return const EmptyStateWidget(
                      icon: Icons.location_off_outlined,
                      title: 'لا توجد دولة أو ولاية مطابقة',
                      subtitle: 'جرّب البحث بالعربية أو الإنجليزية أو فعّل «البحث الشامل».',
                    );
                  }

                  return ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                    itemCount: filteredCountries.length,
                    separatorBuilder: (context, index) =>
                        const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final country = filteredCountries[index];
                      return ListTile(
                        leading: Container(
                          width: 42,
                          height: 42,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: ext.subtleBadgeSurface,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            country.flag.isNotEmpty
                                ? country.flag
                                : country.iso2,
                            style: const TextStyle(fontSize: 22),
                          ),
                        ),
                        title: Text(
                          country.nameAr,
                          style: theme.textTheme.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${country.nameEn} • ${country.states.length} ${country.states.length == 1 ? 'منطقة' : 'ولاية/منطقة'}',
                          style: theme.textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _openCountry(country),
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

class _StatesListView extends StatelessWidget {
  const _StatesListView({
    required this.states,
    required this.scrollController,
    required this.currentLocation,
    required this.showCountrySubtitle,
  });

  final List<WorldStateEntry> states;
  final ScrollController scrollController;
  final PrayerLocation currentLocation;
  final bool showCountrySubtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    return ListView.separated(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      itemCount: states.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final st = states[index];
        final isSelected =
            st.nameAr == currentLocation.cityNameAr &&
            st.countryNameAr == currentLocation.countryAr;
        final badgeText = st.countryIso2 == 'DZ' && st.code.isNotEmpty
            ? st.code
            : (st.countryFlag.isNotEmpty ? st.countryFlag : st.countryIso2);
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
            child: Text(
              badgeText,
              style: st.countryIso2 == 'DZ' && st.code.isNotEmpty
                  ? theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                      fontFeatures: WirdDesignTokens.tabularFigures,
                    )
                  : const TextStyle(fontSize: 18),
            ),
          ),
          title: Text(
            st.nameAr,
            style: theme.textTheme.titleSmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            showCountrySubtitle
                ? '${st.countryNameAr} • ${st.nameEn} • ${st.timezoneId}'
                : '${st.nameEn} • ${st.timezoneId}',
            style: theme.textTheme.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: isSelected
              ? Icon(
                  Icons.check_circle_rounded,
                  color: theme.colorScheme.primary,
                )
              : null,
          onTap: () => Navigator.of(context).pop(st.toCityLocation()),
        );
      },
    );
  }
}

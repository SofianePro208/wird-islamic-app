import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../../hijri_calendar/presentation/hijri_calendar_view.dart';
import '../../tasbih/presentation/tasbih_view.dart';
import '../domain/adhkar_entities.dart';
import 'adhkar_providers.dart';

/// Unified Phase 6 hub combining categorized offline Adhkar (Hisn al-Muslim),
/// persisted electronic Tasbih, and offline Hijri calendar with events.
class AdhkarHubScreen extends ConsumerWidget {
  const AdhkarHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('الأذكار والمسبحة والتقويم'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'الأذكار'),
              Tab(text: 'المسبحة'),
              Tab(text: 'التقويم الهجري'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_AdhkarCategoriesTab(), TasbihView(), HijriCalendarView()],
        ),
      ),
    );
  }
}

class _AdhkarCategoriesTab extends ConsumerStatefulWidget {
  const _AdhkarCategoriesTab();

  @override
  ConsumerState<_AdhkarCategoriesTab> createState() =>
      _AdhkarCategoriesTabState();
}

class _AdhkarCategoriesTabState extends ConsumerState<_AdhkarCategoriesTab> {
  final TextEditingController _searchController = TextEditingController();
  List<AdhkarItemModel>? _searchResults;
  bool _isSearching = false;
  int _searchGeneration = 0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _onSearchChanged(String raw) async {
    final query = raw.trim();
    final gen = ++_searchGeneration;
    if (query.isEmpty) {
      setState(() {
        _searchResults = null;
        _isSearching = false;
      });
      return;
    }
    setState(() => _isSearching = true);
    final todayKey = ref.read(todayDateKeyProvider);
    final res = await ref
        .read(adhkarRepositoryProvider)
        .searchItems(query, todayKey);
    if (!mounted || gen != _searchGeneration) {
      return;
    }
    setState(() {
      _isSearching = false;
      _searchResults = res.valueOrNull ?? const [];
    });
  }

  IconData _iconFor(String key) => switch (key) {
    'wb_sunny' => Icons.wb_sunny_rounded,
    'nights_stay' => Icons.nights_stay_rounded,
    'mosque' => Icons.mosque_rounded,
    'bedtime' => Icons.bedtime_rounded,
    'alarm' => Icons.alarm_rounded,
    'menu_book' => Icons.menu_book_rounded,
    'volunteer_activism' => Icons.volunteer_activism_rounded,
    'account_balance' => Icons.account_balance_rounded,
    'home' => Icons.home_rounded,
    'flight_takeoff' => Icons.flight_takeoff_rounded,
    _ => Icons.auto_awesome_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    final summaryAsync = ref.watch(adhkarDailySummaryProvider);
    String fmt(int n) =>
        ArabicNormalizer.formatNumber(n, useArabicDigits: useArabicDigits);

    return summaryAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => WirdErrorView(
        message: 'تعذّر تحميل الأذكار المحلية.',
        onAction: () => ref.invalidate(adhkarSeedProvider),
      ),
      data: (summary) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            TextField(
              controller: _searchController,
              onChanged: (v) => unawaited(_onSearchChanged(v)),
              decoration: InputDecoration(
                hintText: 'ابحث في الأذكار والأدعية...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        tooltip: 'مسح البحث',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _searchController.clear();
                          unawaited(_onSearchChanged(''));
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                filled: true,
              ),
            ),
            const SizedBox(height: 14),
            if (_isSearching)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_searchResults != null) ...[
              if (_searchResults!.isEmpty)
                const WirdEmptyView(
                  icon: Icons.search_off_rounded,
                  title: 'لا توجد نتائج مطابقة',
                  subtitle: 'جرّب كلمات أخرى مثل: استغفر، الكرسي، السفر.',
                )
              else
                Card(
                  child: Column(
                    children: [
                      for (var i = 0; i < _searchResults!.length; i++) ...[
                        ListTile(
                          title: Text(
                            _searchResults![i].contentAr,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium,
                          ),
                          subtitle: Text(
                            '${_searchResults![i].categoryTitleAr} • ${_searchResults![i].referenceAr}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall,
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => context.push(
                            '${AppRoutes.adhkarCategory}/${_searchResults![i].categoryId}'
                            '?title=${Uri.encodeComponent(_searchResults![i].categoryTitleAr)}',
                          ),
                        ),
                        if (i < _searchResults!.length - 1) const Divider(),
                      ],
                    ],
                  ),
                ),
            ] else ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'إنجاز الورد اليومي',
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                          Text(
                            '${fmt(summary.completedItems)} / ${fmt(summary.totalItems)}',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: summary.progress,
                          minHeight: 7,
                          backgroundColor: ext.subtleBadgeSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const WirdSectionHeader(title: 'أقسام حصن المسلم (دون إنترنت)'),
              for (final cat in summary.categories) ...[
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => context.push(
                      '${AppRoutes.adhkarCategory}/${cat.id}'
                      '?title=${Uri.encodeComponent(cat.titleAr)}',
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: cat.isCompleted
                                  ? theme.colorScheme.primary
                                  : ext.subtleBadgeSurface,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(
                              cat.isCompleted
                                  ? Icons.check_rounded
                                  : _iconFor(cat.iconKey),
                              color: cat.isCompleted
                                  ? theme.colorScheme.onPrimary
                                  : theme.colorScheme.primary,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  cat.titleAr,
                                  style: theme.textTheme.titleSmall,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${fmt(cat.completedItems)} من ${fmt(cat.totalItems)} ذكراً',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ],
        );
      },
    );
  }
}

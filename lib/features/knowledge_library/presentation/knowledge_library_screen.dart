import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/shimmer_box.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/library_entities.dart';
import 'library_providers.dart';

/// Offline Islamic Knowledge Library uniting:
/// 1) Chronological Seerah with saved last-read chapter
/// 2) 24 authentic Prophet Stories with extracted morals
/// 3) Categorized Fiqh & Worship Q&A (Purification, Prayer, Fasting, Zakah...)
class KnowledgeLibraryScreen extends ConsumerStatefulWidget {
  const KnowledgeLibraryScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<KnowledgeLibraryScreen> createState() =>
      _KnowledgeLibraryScreenState();
}

class _KnowledgeLibraryScreenState
    extends ConsumerState<KnowledgeLibraryScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  bool _favoritesOnly = false;
  String? _selectedFiqhCategoryId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openSeerahChapter(SeerahChapter chapter) {
    unawaited(
      ref.read(lastSeerahChapterProvider.notifier).setLastRead(chapter.id),
    );
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _SeerahChapterReaderScreen(chapter: chapter),
        ),
      ),
    );
  }

  void _openProphetStory(ProphetStory story) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _ProphetStoryReaderScreen(story: story),
        ),
      ),
    );
  }

  void _openFiqhTopic(FiqhTopic topic) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _FiqhTopicReaderScreen(topic: topic),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final asyncData = ref.watch(knowledgeLibraryDataProvider);
    final favorites = ref.watch(libraryFavoritesProvider);
    final lastChapterId = ref.watch(lastSeerahChapterProvider);
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    final normQuery = ArabicNormalizer.normalizeForSearch(_query);

    return DefaultTabController(
      initialIndex: widget.initialTab.clamp(0, 2),
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('المكتبة المعرفية'),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'السيرة النبوية'),
              Tab(text: 'قصص الأنبياء'),
              Tab(text: 'فقه العبادات (س/ج)'),
            ],
          ),
        ),
        body: asyncData.when(
          loading: () => const ShimmerListSkeleton(itemCount: 6),
          error: (err, _) => WirdErrorView(
            message: 'تعذّر تحميل بيانات المكتبة المعرفية محلياً.',
            onAction: () => ref.invalidate(knowledgeLibraryDataProvider),
          ),
          data: (data) {
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: Column(
                    children: [
                      TextField(
                        controller: _searchController,
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          hintText: 'ابحث في السيرة أو الأنبياء أو الفقه...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _query.isNotEmpty
                              ? IconButton(
                                  tooltip: 'مسح البحث',
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _query = '');
                                  },
                                  icon: const Icon(Icons.close_rounded),
                                )
                              : null,
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: FilterChip(
                          label: const Text('المفضلة فقط'),
                          selected: _favoritesOnly,
                          onSelected: (v) => setState(() => _favoritesOnly = v),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      // Tab 1: Seerah
                      _buildSeerahTab(
                        data: data,
                        favorites: favorites,
                        lastChapterId: lastChapterId,
                        normQuery: normQuery,
                        useArabicDigits: useArabicDigits,
                        theme: theme,
                        ext: ext,
                      ),
                      // Tab 2: Prophet Stories
                      _buildProphetsTab(
                        data: data,
                        favorites: favorites,
                        normQuery: normQuery,
                        useArabicDigits: useArabicDigits,
                        theme: theme,
                        ext: ext,
                      ),
                      // Tab 3: Fiqh & Salah Q&A
                      _buildFiqhTab(
                        data: data,
                        favorites: favorites,
                        normQuery: normQuery,
                        useArabicDigits: useArabicDigits,
                        theme: theme,
                        ext: ext,
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildSeerahTab({
    required KnowledgeLibraryData data,
    required Set<String> favorites,
    required String? lastChapterId,
    required String normQuery,
    required bool useArabicDigits,
    required ThemeData theme,
    required WirdThemeColors ext,
  }) {
    SeerahChapter? lastChapter;
    if (lastChapterId != null) {
      for (final ch in data.allSeerahChapters) {
        if (ch.id == lastChapterId) {
          lastChapter = ch;
          break;
        }
      }
    }

    final filteredParts = <Widget>[];
    for (final part in data.seerahParts) {
      final matching = part.chapters.where((ch) {
        if (_favoritesOnly && !favorites.contains(ch.favKey)) {
          return false;
        }
        return ch.matchesNormalized(normQuery);
      }).toList();
      if (matching.isEmpty) {
        continue;
      }
      filteredParts.add(WirdSectionHeader(title: part.title));
      for (final ch in matching) {
        final isFav = favorites.contains(ch.favKey);
        final lessonsStr = ArabicNormalizer.formatNumber(
          ch.lessons.length,
          useArabicDigits: useArabicDigits,
        );
        filteredParts.add(
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              title: Text(ch.title, style: theme.textTheme.titleMedium),
              subtitle: Text(
                '${ch.period.isNotEmpty ? '${ch.period} • ' : ''}$lessonsStr دروس',
                style: theme.textTheme.bodySmall,
              ),
              trailing: IconButton(
                tooltip: isFav ? 'إزالة من المفضلة' : 'إضافة للمفضلة',
                onPressed: () => unawaited(
                  ref.read(libraryFavoritesProvider.notifier).toggle(ch.favKey),
                ),
                icon: Icon(
                  isFav
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: isFav ? theme.colorScheme.primary : null,
                ),
              ),
              onTap: () => _openSeerahChapter(ch),
            ),
          ),
        );
      }
      filteredParts.add(const SizedBox(height: 10));
    }

    if (filteredParts.isEmpty) {
      return const WirdEmptyView(
        icon: Icons.menu_book_outlined,
        title: 'لا توجد فصول مطابقة',
        subtitle: 'جرّب تعديل كلمة البحث أو إلغاء فلتر المفضلة.',
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        if (lastChapter != null && normQuery.isEmpty && !_favoritesOnly) ...[
          Card(
            color: ext.goldContainer,
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: Icon(Icons.history_edu_rounded, color: ext.goldAccent),
              title: const Text('متابعة آخر فصل مقروء'),
              subtitle: Text(lastChapter.title),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _openSeerahChapter(lastChapter!),
            ),
          ),
        ],
        ...filteredParts,
      ],
    );
  }

  Widget _buildProphetsTab({
    required KnowledgeLibraryData data,
    required Set<String> favorites,
    required String normQuery,
    required bool useArabicDigits,
    required ThemeData theme,
    required WirdThemeColors ext,
  }) {
    final items = data.prophets.where((p) {
      if (_favoritesOnly && !favorites.contains(p.favKey)) {
        return false;
      }
      return p.matchesNormalized(normQuery);
    }).toList();

    if (items.isEmpty) {
      return const WirdEmptyView(
        icon: Icons.auto_stories_outlined,
        title: 'لا توجد قصص مطابقة',
        subtitle: 'جرّب كلمة بحث أخرى أو اعرض جميع الأنبياء.',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      itemCount: items.length,
      itemBuilder: (context, idx) {
        final story = items[idx];
        final isFav = favorites.contains(story.favKey);
        final numStr = ArabicNormalizer.formatNumber(
          story.order,
          useArabicDigits: useArabicDigits,
        );
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: ext.subtleBadgeSurface,
              foregroundColor: theme.colorScheme.primary,
              child: Text(numStr),
            ),
            title: Text(story.nameAr, style: theme.textTheme.titleMedium),
            subtitle: Text(
              story.summaryAr,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
            trailing: IconButton(
              tooltip: isFav ? 'إزالة من المفضلة' : 'إضافة للمفضلة',
              onPressed: () => unawaited(
                ref
                    .read(libraryFavoritesProvider.notifier)
                    .toggle(story.favKey),
              ),
              icon: Icon(
                isFav ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                color: isFav ? theme.colorScheme.primary : null,
              ),
            ),
            onTap: () => _openProphetStory(story),
          ),
        );
      },
    );
  }

  Widget _buildFiqhTab({
    required KnowledgeLibraryData data,
    required Set<String> favorites,
    required String normQuery,
    required bool useArabicDigits,
    required ThemeData theme,
    required WirdThemeColors ext,
  }) {
    final matchingTopics = data.allFiqhTopics.where((t) {
      if (_selectedFiqhCategoryId != null &&
          t.categoryId != _selectedFiqhCategoryId) {
        return false;
      }
      if (_favoritesOnly && !favorites.contains(t.favKey)) {
        return false;
      }
      return t.matchesNormalized(normQuery);
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('الكل'),
                selected: _selectedFiqhCategoryId == null,
                onSelected: (_) =>
                    setState(() => _selectedFiqhCategoryId = null),
              ),
              const SizedBox(width: 6),
              for (final cat in data.fiqhCategories) ...[
                ChoiceChip(
                  label: Text(cat.title),
                  selected: _selectedFiqhCategoryId == cat.id,
                  onSelected: (_) =>
                      setState(() => _selectedFiqhCategoryId = cat.id),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (matchingTopics.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 32),
            child: WirdEmptyView(
              icon: Icons.help_outline_rounded,
              title: 'لا توجد مسائل مطابقة',
              subtitle: 'جرّب تغيير التصنيف أو كلمة البحث.',
            ),
          )
        else
          for (final topic in matchingTopics) ...[
            Builder(
              builder: (context) {
                final isFav = favorites.contains(topic.favKey);
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    title: Text(
                      topic.question,
                      style: theme.textTheme.titleSmall,
                    ),
                    subtitle: Text(
                      '${topic.categoryTitle}${topic.intro.isNotEmpty ? ' • ${topic.intro}' : ''}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                    trailing: IconButton(
                      tooltip: isFav ? 'إزالة من المفضلة' : 'إضافة للمفضلة',
                      onPressed: () => unawaited(
                        ref
                            .read(libraryFavoritesProvider.notifier)
                            .toggle(topic.favKey),
                      ),
                      icon: Icon(
                        isFav
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        color: isFav ? theme.colorScheme.primary : null,
                      ),
                    ),
                    onTap: () => _openFiqhTopic(topic),
                  ),
                );
              },
            ),
          ],
      ],
    );
  }
}

class _SeerahChapterReaderScreen extends ConsumerWidget {
  const _SeerahChapterReaderScreen({required this.chapter});

  final SeerahChapter chapter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final favorites = ref.watch(libraryFavoritesProvider);
    final isFav = favorites.contains(chapter.favKey);

    return Scaffold(
      appBar: AppBar(
        title: Text(chapter.title),
        actions: [
          IconButton(
            tooltip: isFav ? 'إزالة من المفضلة' : 'إضافة للمفضلة',
            onPressed: () => unawaited(
              ref
                  .read(libraryFavoritesProvider.notifier)
                  .toggle(chapter.favKey),
            ),
            icon: Icon(
              isFav ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
        children: [
          Text(
            '${chapter.partTitle}${chapter.period.isNotEmpty ? ' • ${chapter.period}' : ''}',
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 12),
          for (final lesson in chapter.lessons) ...[
            Card(
              margin: const EdgeInsets.only(bottom: 14),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(lesson.title, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 10),
                    for (final b in lesson.blocks) ...[
                      if (b.type == 'h' || b.type == 's')
                        Padding(
                          padding: const EdgeInsets.only(top: 10, bottom: 4),
                          child: Text(
                            b.text,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        )
                      else if (b.type == 'a')
                        Container(
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: ext.subtleBadgeSurface,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            b.text,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: AppConstants.quranFontFamily,
                              fontSize: 19,
                              height: 1.9,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        )
                      else if (b.type == 'l')
                        Container(
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: ext.goldContainer.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (b.label.isNotEmpty) ...[
                                Text(
                                  b.label,
                                  style: theme.textTheme.titleSmall,
                                ),
                                const SizedBox(height: 4),
                              ],
                              Text(
                                b.text,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  height: 1.75,
                                ),
                              ),
                            ],
                          ),
                        )
                      else if (b.type == 'b')
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text(
                            '• ${b.text}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              height: 1.75,
                            ),
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            b.text,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              height: 1.8,
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProphetStoryReaderScreen extends ConsumerWidget {
  const _ProphetStoryReaderScreen({required this.story});

  final ProphetStory story;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final favorites = ref.watch(libraryFavoritesProvider);
    final isFav = favorites.contains(story.favKey);

    return Scaffold(
      appBar: AppBar(
        title: Text(story.nameAr),
        actions: [
          IconButton(
            tooltip: isFav ? 'إزالة من المفضلة' : 'إضافة للمفضلة',
            onPressed: () => unawaited(
              ref.read(libraryFavoritesProvider.notifier).toggle(story.favKey),
            ),
            icon: Icon(
              isFav ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
        children: [
          Card(
            color: ext.subtleBadgeSurface,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                story.summaryAr,
                style: theme.textTheme.bodyLarge?.copyWith(height: 1.75),
              ),
            ),
          ),
          const SizedBox(height: 14),
          for (final ch in story.chapters) ...[
            Card(
              margin: const EdgeInsets.only(bottom: 14),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(ch.titleAr, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text(
                      ch.contentAr,
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.85),
                    ),
                    if (ch.quranReferences.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final refText in ch.quranReferences)
                            Chip(
                              label: Text(refText),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                    ],
                    if (ch.lessonsAr.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: ext.goldContainer.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'الدروس والعبر المستفادة:',
                              style: theme.textTheme.titleSmall,
                            ),
                            const SizedBox(height: 4),
                            for (final lesson in ch.lessonsAr)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2,
                                ),
                                child: Text(
                                  '• $lesson',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurface,
                                    height: 1.6,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FiqhTopicReaderScreen extends ConsumerWidget {
  const _FiqhTopicReaderScreen({required this.topic});

  final FiqhTopic topic;

  String _plainCopyText() {
    final buf = StringBuffer()
      ..writeln(topic.question)
      ..writeln();
    if (topic.intro.isNotEmpty) {
      buf.writeln(topic.intro);
      buf.writeln();
    }
    for (final b in topic.blocks) {
      buf.writeln(b.text);
      if (b.reference.isNotEmpty) {
        buf.writeln('(${b.reference})');
      }
      buf.writeln();
    }
    return buf.toString().trim();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final favorites = ref.watch(libraryFavoritesProvider);
    final isFav = favorites.contains(topic.favKey);

    return Scaffold(
      appBar: AppBar(
        title: Text(topic.categoryTitle),
        actions: [
          IconButton(
            tooltip: 'نسخ المسألة',
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: _plainCopyText()));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تم نسخ المسألة الفقهية.')),
                );
              }
            },
            icon: const Icon(Icons.copy_rounded),
          ),
          IconButton(
            tooltip: isFav ? 'إزالة من المفضلة' : 'إضافة للمفضلة',
            onPressed: () => unawaited(
              ref.read(libraryFavoritesProvider.notifier).toggle(topic.favKey),
            ),
            icon: Icon(
              isFav ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
        children: [
          Text(topic.question, style: theme.textTheme.headlineSmall),
          if (topic.intro.isNotEmpty) ...[
            const SizedBox(height: 12),
            Card(
              color: ext.subtleBadgeSurface,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  topic.intro,
                  style: theme.textTheme.bodyLarge?.copyWith(height: 1.75),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          for (final b in topic.blocks) ...[
            if (b.type == 'heading')
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 4),
                child: Text(
                  b.text,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              )
            else if (b.type == 'verse')
              Container(
                margin: const EdgeInsets.symmetric(vertical: 6),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ext.subtleBadgeSurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Text(
                      b.text,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppConstants.quranFontFamily,
                        fontSize: 19,
                        height: 1.9,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    if (b.reference.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(b.reference, style: theme.textTheme.labelSmall),
                    ],
                  ],
                ),
              )
            else if (b.type == 'hadith')
              Container(
                margin: const EdgeInsets.symmetric(vertical: 6),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ext.goldContainer.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      b.text,
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.75),
                    ),
                    if (b.reference.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(b.reference, style: theme.textTheme.labelSmall),
                    ],
                  ],
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Text(
                  b.text,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.8),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

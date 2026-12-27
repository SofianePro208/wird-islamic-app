import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../../privacy_lock/domain/privacy_lock_entities.dart';
import '../../privacy_lock/presentation/privacy_gate.dart';
import '../../quran/domain/quran_entities.dart';
import '../../quran/presentation/quran_providers.dart';
import '../domain/tadabbur_entities.dart';
import 'tadabbur_providers.dart';

/// Personal Tadabbur reflections journal with normalized search, tag filters,
/// and plain-text export.
class TadabburScreen extends ConsumerStatefulWidget {
  const TadabburScreen({super.key});

  @override
  ConsumerState<TadabburScreen> createState() => _TadabburScreenState();
}

class _TadabburScreenState extends ConsumerState<TadabburScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  String? _activeTag;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _exportAll(List<TadabburNote> notes) async {
    final text = TadabburNote.exportAsPlainText(notes);
    if (text.isEmpty) return;
    await SharePlus.instance.share(ShareParams(text: text));
  }

  Future<void> _openEditDialog(TadabburNote note) async {
    final ctrl = TextEditingController(text: note.content);
    try {
      final savedText = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('تعديل تدبر ${note.surahNameAr} (${note.ayahNumber})'),
          content: TextField(
            controller: ctrl,
            maxLines: 5,
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(ctrl.text.trim()),
              child: const Text('حفظ'),
            ),
          ],
        ),
      );
      if (savedText != null && savedText.isNotEmpty && mounted) {
        await ref
            .read(tadabburNotesProvider.notifier)
            .addOrUpdate(
              id: note.id,
              riwayah: note.riwayah,
              surahId: note.surahId,
              surahNameAr: note.surahNameAr,
              ayahNumber: note.ayahNumber,
              pageNumber: note.pageNumber,
              content: savedText,
              tags: note.tags,
            );
      }
    } finally {
      ctrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final notes = ref.watch(tadabburNotesProvider);
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    final allTags = <String>{for (final n in notes) ...n.tags}
        .toList(growable: false);
    final filtered = TadabburNote.filter(notes, query: _query, tag: _activeTag);

    return PrivacyGate(
      section: PrivacySection.tadabbur,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('دفتر التدبر'),
          actions: [
            if (notes.isNotEmpty)
              IconButton(
                tooltip: 'تصدير نصي',
                onPressed: () => unawaited(_exportAll(filtered)),
                icon: const Icon(Icons.share_outlined),
              ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'ابحث في التدبرات أو السور أو الوسوم...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'مسح',
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  isDense: true,
                ),
              ),
            ),
            if (allTags.isNotEmpty)
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: ChoiceChip(
                        label: const Text('الكل'),
                        selected: _activeTag == null,
                        onSelected: (_) => setState(() => _activeTag = null),
                      ),
                    ),
                    for (final tag in allTags)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: ChoiceChip(
                          label: Text(tag),
                          selected: _activeTag == tag,
                          onSelected: (_) => setState(
                            () => _activeTag = _activeTag == tag ? null : tag,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: filtered.isEmpty
                  ? WirdEmptyView(
                      icon: Icons.edit_note_rounded,
                      title: notes.isEmpty
                          ? 'دفتر التدبر فارغ حالياً'
                          : 'لا توجد ملاحظات مطابقة',
                      subtitle: notes.isEmpty
                          ? 'اضغط على أي آية أثناء القراءة واختر «إضافة ملاحظة / تدبر» لحفظ خواطرك.'
                          : 'جرّب مسح البحث أو اختيار وسم آخر.',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final note = filtered[index];
                        final ayahLabel = ArabicNormalizer.formatNumber(
                          note.ayahNumber,
                          useArabicDigits: useArabicDigits,
                        );
                        final pageLabel = ArabicNormalizer.formatNumber(
                          note.pageNumber,
                          useArabicDigits: useArabicDigits,
                        );
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'سورة ${note.surahNameAr} • آية $ayahLabel • ص $pageLabel',
                                        style: theme.textTheme.titleSmall,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: ext.subtleBadgeSurface,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        note.riwayah == QuranRiwayah.warsh
                                            ? 'ورش'
                                            : 'حفص',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: theme.colorScheme.primary,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                SelectableText(
                                  note.content,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    height: 1.65,
                                  ),
                                ),
                                if (note.tags.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      for (final tag in note.tags)
                                        Chip(
                                          label: Text(tag),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                    ],
                                  ),
                                ],
                                const Divider(height: 16),
                                Wrap(
                                  spacing: 4,
                                  runSpacing: 4,
                                  alignment: WrapAlignment.spaceBetween,
                                  children: [
                                    TextButton.icon(
                                      onPressed: () async {
                                        if (ref.read(quranRiwayahProvider) !=
                                            note.riwayah) {
                                          await ref
                                              .read(
                                                quranRiwayahProvider.notifier,
                                              )
                                              .setRiwayah(note.riwayah);
                                        }
                                        if (!context.mounted) return;
                                        unawaited(
                                          context.push(
                                            '${AppRoutes.quranRead}?page=${note.pageNumber}&surah=${note.surahId}&ayah=${note.ayahNumber}',
                                          ),
                                        );
                                      },
                                      icon: const Icon(
                                        Icons.menu_book_outlined,
                                        size: 16,
                                      ),
                                      label: const Text('الآية'),
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          tooltip: 'نسخ',
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () async {
                                            await Clipboard.setData(
                                              ClipboardData(text: note.content),
                                            );
                                            if (!context.mounted) return;
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              const SnackBar(
                                                content: Text('تم نسخ التدبر.'),
                                              ),
                                            );
                                          },
                                          icon: const Icon(
                                            Icons.copy_rounded,
                                            size: 18,
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'تعديل',
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () =>
                                              _openEditDialog(note),
                                          icon: const Icon(
                                            Icons.edit_outlined,
                                            size: 18,
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'حذف',
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () => unawaited(
                                            ref
                                                .read(
                                                  tadabburNotesProvider
                                                      .notifier,
                                                )
                                                .deleteById(note.id),
                                          ),
                                          icon: Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                            color: theme.colorScheme.error,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

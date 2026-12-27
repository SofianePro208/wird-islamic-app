import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../share_studio/presentation/share_card_studio.dart';
import '../domain/quran_entities.dart';
import 'quran_providers.dart';
import 'quran_study_providers.dart';

/// Designed Ayah Share Card Studio preview & high-DPI PNG exporter backed by
/// [ShareCardStudioView] (`1:1` & `9:16`, 6 calm templates, optional downloaded
/// translation, 3x export to Share or Gallery).
class AyahShareCardScreen extends ConsumerStatefulWidget {
  const AyahShareCardScreen({
    super.key,
    required this.surahId,
    required this.startAyah,
  });

  final int surahId;
  final int startAyah;

  @override
  ConsumerState<AyahShareCardScreen> createState() =>
      _AyahShareCardScreenState();
}

class _AyahShareCardScreenState extends ConsumerState<AyahShareCardScreen> {
  late int _endAyah;
  bool _loadFailed = false;
  List<AyahEntry>? _surahAyahs;

  static const int _maxRangeLength = 5;

  @override
  void initState() {
    super.initState();
    _endAyah = widget.startAyah;
    unawaited(_loadSurahAyahs());
  }

  Future<void> _loadSurahAyahs() async {
    setState(() => _loadFailed = false);
    final riwayah = ref.read(quranRiwayahProvider);
    final res = await ref
        .read(quranRepositoryProvider)
        .getSurahAyahs(widget.surahId, riwayah: riwayah);
    if (!mounted) {
      return;
    }
    final list = res.valueOrNull;
    setState(() {
      if (list == null || list.isEmpty) {
        _loadFailed = true;
      } else {
        _surahAyahs = list;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    final riwayah = ref.watch(quranRiwayahProvider);
    final activeTranslationId = ref.watch(activeTranslationIdProvider);
    final ayahs = _surahAyahs;
    final selectedAyahs = ayahs == null
        ? const <AyahEntry>[]
        : ayahs
              .where(
                (a) =>
                    a.ayahNumber >= widget.startAyah &&
                    a.ayahNumber <= _endAyah,
              )
              .toList(growable: false);
    final maxEnd = ayahs == null
        ? widget.startAyah
        : (widget.startAyah + _maxRangeLength - 1).clamp(
            widget.startAyah,
            ayahs.length,
          );
    final surahName = selectedAyahs.isNotEmpty
        ? selectedAyahs.first.surahNameAr
        : '';

    final ayahLabel = widget.startAyah == _endAyah
        ? 'آية ${ArabicNormalizer.formatNumber(widget.startAyah, useArabicDigits: useArabicDigits)}'
        : 'الآيات ${ArabicNormalizer.formatNumber(widget.startAyah, useArabicDigits: useArabicDigits)}–${ArabicNormalizer.formatNumber(_endAyah, useArabicDigits: useArabicDigits)}';

    final cardText = selectedAyahs
        .map((a) {
          final numStr = ArabicNormalizer.toArabicDigits(
            a.ayahNumber.toString(),
          );
          return '${a.textUthmani} ﴿$numStr﴾';
        })
        .join(' ');

    final translationAsync = widget.startAyah == _endAyah
        ? ref.watch(
            verseTranslationProvider((
              editionId: activeTranslationId,
              surahId: widget.surahId,
              ayahNumber: widget.startAyah,
            )),
          )
        : null;
    final translationText = translationAsync?.asData?.value;

    return Scaffold(
      appBar: AppBar(title: const Text('استوديو بطاقة الآية')),
      body: _loadFailed
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'تعذّر تحميل الآيات حالياً.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => unawaited(_loadSurahAyahs()),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              ),
            )
          : ayahs == null
          ? const Center(child: CircularProgressIndicator())
          : ShareCardStudioView(
              bodyText: cardText,
              referenceText: 'سورة $surahName • $ayahLabel',
              referenceToggleLabel: 'إظهار اسم السورة ورقم الآية',
              translationText: translationText,
              shareCaption: 'سورة $surahName ($ayahLabel) — تطبيق وِرد',
              filePrefix: 'wird_ayah_card_',
              bodyFontFamily: riwayah == QuranRiwayah.warsh
                  ? AppConstants.warshFontFamily
                  : AppConstants.quranFontFamily,
              initialFontSize: selectedAyahs.length > 2 ? 18.0 : 22.0,
              extraControls: maxEnd > widget.startAyah
                  ? Row(
                      children: [
                        Expanded(
                          child: Text(
                            'نطاق الآيات (حتى آية ${ArabicNormalizer.formatNumber(_endAyah, useArabicDigits: useArabicDigits)})',
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        IconButton(
                          tooltip: 'تقليص النطاق',
                          onPressed: _endAyah > widget.startAyah
                              ? () => setState(() => _endAyah--)
                              : null,
                          icon: const Icon(Icons.remove_circle_outline_rounded),
                        ),
                        IconButton(
                          tooltip: 'توسيع النطاق',
                          onPressed: _endAyah < maxEnd
                              ? () => setState(() => _endAyah++)
                              : null,
                          icon: const Icon(Icons.add_circle_outline_rounded),
                        ),
                      ],
                    )
                  : null,
            ),
    );
  }
}

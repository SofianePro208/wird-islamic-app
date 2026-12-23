import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../domain/quran_entities.dart';
import 'quran_providers.dart';

/// Visual template options for designed Ayah share cards.
enum AyahCardTemplate {
  dark(
    labelAr: 'داكن',
    gradientStart: Color(0xFF0E1B18),
    gradientEnd: Color(0xFF18312B),
    textColor: Color(0xFFF3EFE6),
    accentColor: Color(0xFFE3BE62),
    mutedColor: Color(0xFFAABCB5),
  ),
  warmPaper(
    labelAr: 'ورقي دافئ',
    gradientStart: Color(0xFFF7EFE0),
    gradientEnd: Color(0xFFEEE0C5),
    textColor: Color(0xFF2B2114),
    accentColor: Color(0xFF9C7220),
    mutedColor: Color(0xFF6B583F),
  ),
  emerald(
    labelAr: 'زمردي',
    gradientStart: Color(0xFF0C4D3E),
    gradientEnd: Color(0xFF08352B),
    textColor: Color(0xFFFFFFFF),
    accentColor: Color(0xFFE6C873),
    mutedColor: Color(0xFFCDE5DC),
  ),
  light(
    labelAr: 'فاتح',
    gradientStart: Color(0xFFFFFFFF),
    gradientEnd: Color(0xFFF2F5F3),
    textColor: Color(0xFF16231F),
    accentColor: Color(0xFF0F5C4A),
    mutedColor: Color(0xFF5A6B64),
  );

  const AyahCardTemplate({
    required this.labelAr,
    required this.gradientStart,
    required this.gradientEnd,
    required this.textColor,
    required this.accentColor,
    required this.mutedColor,
  });

  final String labelAr;
  final Color gradientStart;
  final Color gradientEnd;
  final Color textColor;
  final Color accentColor;
  final Color mutedColor;
}

/// Designed Ayah Share Card preview and high-DPI PNG generator backed by
/// [RepaintBoundary] and `share_plus` with automatic temp-file cleanup.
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
  final GlobalKey _boundaryKey = GlobalKey();
  AyahCardTemplate _template = AyahCardTemplate.emerald;
  bool _showSurahName = true;
  bool _showAyahNumber = true;
  bool _showAppName = true;
  late int _endAyah;
  bool _isSharing = false;
  bool _loadFailed = false;
  List<AyahEntry>? _surahAyahs;

  static const int _maxRangeLength = 5;
  static const String _tempPrefix = 'wird_ayah_card_';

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

  Future<void> _cleanupOldTempFiles(Directory tempDir) async {
    try {
      await for (final entity in tempDir.list()) {
        if (entity is File && p.basename(entity.path).startsWith(_tempPrefix)) {
          await entity.delete();
        }
      }
    } on Object {
      // Best-effort cleanup of stale share previews.
    }
  }

  Future<void> _generateAndShare() async {
    if (_isSharing) {
      return;
    }
    setState(() => _isSharing = true);
    File? outputFile;
    try {
      final renderObject = _boundaryKey.currentContext?.findRenderObject();
      if (renderObject is! RenderRepaintBoundary) {
        return;
      }
      final image = await renderObject.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null) {
        return;
      }
      final tempDir = await getTemporaryDirectory();
      await _cleanupOldTempFiles(tempDir);
      final fileName =
          '$_tempPrefix${widget.surahId}_${widget.startAyah}_${_endAyah}_${DateTime.now().millisecondsSinceEpoch}.png';
      outputFile = File(p.join(tempDir.path, fileName));
      await outputFile.writeAsBytes(byteData.buffer.asUint8List(), flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(outputFile.path, mimeType: 'image/png')],
          text: 'مشاركة من تطبيق وِرد',
        ),
      );
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذّر إنشاء صورة البطاقة حالياً. حاول مرة أخرى.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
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
          return _showAyahNumber ? '${a.textUthmani} ﴿$numStr﴾' : a.textUthmani;
        })
        .join(' ');

    return Scaffold(
      appBar: AppBar(title: const Text('مشاركة الآية كصورة')),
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
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                RepaintBoundary(
                  key: _boundaryKey,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 28,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: LinearGradient(
                        begin: AlignmentDirectional.topStart,
                        end: AlignmentDirectional.bottomEnd,
                        colors: [
                          _template.gradientStart,
                          _template.gradientEnd,
                        ],
                      ),
                      border: Border.all(
                        color: _template.accentColor.withValues(alpha: 0.35),
                        width: 1.4,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 48,
                          height: 2,
                          decoration: BoxDecoration(
                            color: _template.accentColor.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          cardText,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily:
                                ref.watch(quranRiwayahProvider) ==
                                    QuranRiwayah.warsh
                                ? AppConstants.warshFontFamily
                                : AppConstants.quranFontFamily,
                            fontSize: selectedAyahs.length > 2 ? 19 : 23,
                            height: 2.1,
                            color: _template.textColor,
                          ),
                        ),
                        const SizedBox(height: 20),
                        if (_showSurahName || _showAyahNumber)
                          Text(
                            [
                              if (_showSurahName) 'سورة $surahName',
                              if (_showAyahNumber) ayahLabel,
                            ].join(' • '),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: _template.accentColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        if (_showAppName) ...[
                          const SizedBox(height: 10),
                          Text(
                            'تطبيق ${AppConstants.appName}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: _template.mutedColor,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text('اختر قالب الخلفية', style: theme.textTheme.titleSmall),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AyahCardTemplate.values.map((tpl) {
                    return ChoiceChip(
                      label: Text(tpl.labelAr),
                      selected: _template == tpl,
                      onSelected: (_) => setState(() => _template = tpl),
                    );
                  }).toList(),
                ),
                if (maxEnd > widget.startAyah) ...[
                  const SizedBox(height: 16),
                  Row(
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
                  ),
                ],
                const SizedBox(height: 12),
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: const Text('إظهار اسم السورة'),
                        value: _showSurahName,
                        onChanged: (v) => setState(() => _showSurahName = v),
                      ),
                      const Divider(),
                      SwitchListTile(
                        title: const Text('إظهار رقم الآية'),
                        value: _showAyahNumber,
                        onChanged: (v) => setState(() => _showAyahNumber = v),
                      ),
                      const Divider(),
                      SwitchListTile(
                        title: const Text('إظهار اسم التطبيق (وِرد)'),
                        value: _showAppName,
                        onChanged: (v) => setState(() => _showAppName = v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _isSharing
                      ? null
                      : () => unawaited(_generateAndShare()),
                  icon: _isSharing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.share_rounded),
                  label: Text(
                    _isSharing ? 'جاري إنشاء الصورة...' : 'مشاركة البطاقة الآن',
                  ),
                ),
              ],
            ),
    );
  }
}

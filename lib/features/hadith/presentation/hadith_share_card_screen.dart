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
import '../../../core/widgets/state_views.dart';
import '../domain/hadith_entities.dart';
import 'hadith_providers.dart';

/// Visual template options matching the Phase 9 designed share card system.
enum HadithCardTemplate {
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

  const HadithCardTemplate({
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

/// Designed Hadith Share Card preview and high-DPI PNG generator backed by
/// [RepaintBoundary] and `share_plus` with stale temp-file cleanup.
class HadithShareCardScreen extends ConsumerStatefulWidget {
  const HadithShareCardScreen({super.key, required this.hadithId});

  final int hadithId;

  @override
  ConsumerState<HadithShareCardScreen> createState() =>
      _HadithShareCardScreenState();
}

class _HadithShareCardScreenState extends ConsumerState<HadithShareCardScreen> {
  final GlobalKey _boundaryKey = GlobalKey();
  HadithCardTemplate _template = HadithCardTemplate.emerald;
  bool _showTitle = true;
  bool _showAttribution = true;
  bool _showAppName = true;
  bool _isSharing = false;

  static const String _tempPrefix = 'wird_hadith_card_';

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

  Future<void> _generateAndShare(NawawiHadith hadith) async {
    if (_isSharing) {
      return;
    }
    setState(() => _isSharing = true);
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
          '$_tempPrefix${hadith.id}_${DateTime.now().millisecondsSinceEpoch}.png';
      final outputFile = File(p.join(tempDir.path, fileName));
      await outputFile.writeAsBytes(byteData.buffer.asUint8List(), flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(outputFile.path, mimeType: 'image/png')],
          text: 'الحديث ${hadith.id} من الأربعين النووية — تطبيق وِرد',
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
    final hadithsAsync = ref.watch(nawawiHadithsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('مشاركة الحديث كصورة')),
      body: hadithsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => WirdErrorView(
          message: 'تعذّر تحميل الحديث حالياً.',
          technicalDetails: error.toString(),
          onAction: () => ref.invalidate(nawawiHadithsProvider),
        ),
        data: (hadiths) {
          final hadith = hadiths.firstWhere(
            (h) => h.id == widget.hadithId,
            orElse: () => hadiths.first,
          );
          final numStr = ArabicNormalizer.formatNumber(
            hadith.id,
            useArabicDigits: useArabicDigits,
          );
          final textFontSize = hadith.text.length > 700
              ? 13.5
              : hadith.text.length > 420
              ? 15.5
              : 18.0;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              RepaintBoundary(
                key: _boundaryKey,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 26,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.topStart,
                      end: AlignmentDirectional.bottomEnd,
                      colors: [_template.gradientStart, _template.gradientEnd],
                    ),
                    border: Border.all(
                      color: _template.accentColor.withValues(alpha: 0.35),
                      width: 1.4,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_showTitle) ...[
                        Text(
                          'الأربعون النووية • الحديث $numStr',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: _template.accentColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          hadith.title,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: _template.textColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Container(
                        width: 48,
                        height: 2,
                        decoration: BoxDecoration(
                          color: _template.accentColor.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        hadith.text,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: AppConstants.quranFontFamily,
                          fontSize: textFontSize,
                          height: 1.95,
                          color: _template.textColor,
                        ),
                      ),
                      if (_showAttribution) ...[
                        const SizedBox(height: 18),
                        Text(
                          '${hadith.narrator} • ${hadith.source}',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: _template.accentColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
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
                children: HadithCardTemplate.values.map((tpl) {
                  return ChoiceChip(
                    label: Text(tpl.labelAr),
                    selected: _template == tpl,
                    onSelected: (_) => setState(() => _template = tpl),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text('إظهار عنوان الحديث ورقمه'),
                      value: _showTitle,
                      onChanged: (v) => setState(() => _showTitle = v),
                    ),
                    const Divider(),
                    SwitchListTile(
                      title: const Text('إظهار الراوي والتخريج'),
                      value: _showAttribution,
                      onChanged: (v) => setState(() => _showAttribution = v),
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
                    : () => unawaited(_generateAndShare(hadith)),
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
          );
        },
      ),
    );
  }
}

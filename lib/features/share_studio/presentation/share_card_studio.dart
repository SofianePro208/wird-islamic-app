import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/platform/platform_capabilities.dart';
import '../../../core/widgets/islamic_pattern_painter.dart';
import '../../prayer_times/presentation/prayer_providers.dart';
import '../domain/share_card_entities.dart';

/// Unified high-DPI (3x) visual editor for sharing Quran ayahs, Hadiths,
/// and Adhkar as `1:1` square or `9:16` Story cards with 6 calm Islamic
/// palettes, subtle geometric background, font control, optional reference /
/// translation, subtle «تطبيق وِرد» footer, direct Share, and Gallery save.
class ShareCardStudioView extends ConsumerStatefulWidget {
  const ShareCardStudioView({
    super.key,
    required this.bodyText,
    required this.referenceText,
    required this.shareCaption,
    required this.filePrefix,
    this.headerLabel,
    this.translationText,
    this.bodyFontFamily = AppConstants.quranFontFamily,
    this.initialFontSize = 21.0,
    this.minFontSize = 13.0,
    this.maxFontSize = 30.0,
    this.referenceToggleLabel = 'إظهار المرجع',
    this.extraControls,
  });

  final String bodyText;
  final String referenceText;
  final String shareCaption;
  final String filePrefix;
  final String? headerLabel;
  final String? translationText;
  final String bodyFontFamily;
  final double initialFontSize;
  final double minFontSize;
  final double maxFontSize;
  final String referenceToggleLabel;
  final Widget? extraControls;

  @override
  ConsumerState<ShareCardStudioView> createState() =>
      _ShareCardStudioViewState();
}

class _ShareCardStudioViewState extends ConsumerState<ShareCardStudioView> {
  final GlobalKey _boundaryKey = GlobalKey();
  ShareCardAspect _aspect = ShareCardAspect.square;
  ShareCardTemplate _template = ShareCardTemplate.emerald;
  late double _fontSize;
  bool _showReference = true;
  bool _showTranslation = true;
  bool _showAppSignature = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _fontSize = widget.initialFontSize.clamp(
      widget.minFontSize,
      widget.maxFontSize,
    );
  }

  Future<Uint8List?> _renderPngBytes() async {
    final renderObject = _boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) {
      return null;
    }
    final image = await renderObject.toImage(pixelRatio: 3.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return byteData?.buffer.asUint8List();
  }

  Future<void> _cleanupOldTempFiles(Directory tempDir) async {
    try {
      await for (final entity in tempDir.list()) {
        if (entity is File &&
            p.basename(entity.path).startsWith(widget.filePrefix)) {
          await entity.delete();
        }
      }
    } on Object {
      // Best-effort cleanup of stale preview images.
    }
  }

  Future<void> _shareCard() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final pngBytes = await _renderPngBytes();
      if (pngBytes == null) return;
      final tempDir = await getTemporaryDirectory();
      await _cleanupOldTempFiles(tempDir);
      final fileName =
          '${widget.filePrefix}${DateTime.now().millisecondsSinceEpoch}.png';
      final file = File(p.join(tempDir.path, fileName));
      await file.writeAsBytes(pngBytes, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(file.path, mimeType: 'image/png')],
          text: widget.shareCaption,
        ),
      );
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذّر إنشاء صورة البطاقة حالياً. حاول مجدداً.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveToGallery() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final pngBytes = await _renderPngBytes();
      if (pngBytes == null) return;
      final fileName =
          '${widget.filePrefix}${DateTime.now().millisecondsSinceEpoch}.png';
      final saved = await ref
          .read(wirdPlatformBridgeProvider)
          .saveImageToGallery(fileName: fileName, bytes: pngBytes);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saved
                ? (PlatformCapabilities.currentIsIOS
                      ? 'تم حفظ البطاقة بدقة عالية في تطبيق الصور (Photos).'
                      : 'تم حفظ البطاقة بدقة عالية في الاستوديو (Pictures/Wird).')
                : 'تم إلغاء الحفظ أو تعذّر الوصول إلى الاستوديو.',
          ),
        ),
      );
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذّر حفظ الصورة في الاستوديو حالياً.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasTranslation =
        widget.translationText != null &&
        widget.translationText!.trim().isNotEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: _aspect == ShareCardAspect.story ? 260 : 360,
            ),
            child: RepaintBoundary(
              key: _boundaryKey,
              child: AspectRatio(
                aspectRatio: _aspect.aspectRatio,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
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
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: IslamicPatternPainter(
                              color: _template.patternColor.withValues(
                                alpha: 0.045,
                              ),
                              cellSize: 48,
                            ),
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: _aspect == ShareCardAspect.story
                                ? 18
                                : 22,
                            vertical: _aspect == ShareCardAspect.story
                                ? 24
                                : 20,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (widget.headerLabel != null &&
                                  widget.headerLabel!.isNotEmpty) ...[
                                Text(
                                  widget.headerLabel!,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: _template.accentColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                              ],
                              Container(
                                width: 44,
                                height: 2,
                                decoration: BoxDecoration(
                                  color: _template.accentColor.withValues(
                                    alpha: 0.72,
                                  ),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Flexible(
                                child: Center(
                                  child: SingleChildScrollView(
                                    physics:
                                        const NeverScrollableScrollPhysics(),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          widget.bodyText,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontFamily: widget.bodyFontFamily,
                                            fontSize: _fontSize,
                                            height: 1.9,
                                            color: _template.textColor,
                                          ),
                                        ),
                                        if (hasTranslation &&
                                            _showTranslation) ...[
                                          const SizedBox(height: 12),
                                          Text(
                                            widget.translationText!,
                                            textAlign: TextAlign.center,
                                            textDirection: TextDirection.ltr,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  color: _template.mutedColor,
                                                  height: 1.45,
                                                ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (_showReference &&
                                  widget.referenceText.trim().isNotEmpty)
                                Text(
                                  widget.referenceText,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: _template.accentColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              if (_showAppSignature) ...[
                                const SizedBox(height: 6),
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
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text('المقاس', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<ShareCardAspect>(
            segments: [
              for (final aspect in ShareCardAspect.values)
                ButtonSegment<ShareCardAspect>(
                  value: aspect,
                  label: Text(aspect.labelAr),
                  icon: Icon(
                    aspect == ShareCardAspect.square
                        ? Icons.crop_square_rounded
                        : Icons.stay_current_portrait_rounded,
                  ),
                ),
            ],
            selected: <ShareCardAspect>{_aspect},
            onSelectionChanged: (sel) => setState(() => _aspect = sel.first),
          ),
        ),
        const SizedBox(height: 16),
        Text('قالب الخلفية (6 قوالب)', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: ShareCardTemplate.values.map((tpl) {
            return ChoiceChip(
              avatar: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [tpl.gradientStart, tpl.accentColor],
                  ),
                ),
              ),
              label: Text(tpl.labelAr),
              selected: _template == tpl,
              onSelected: (_) => setState(() => _template = tpl),
            );
          }).toList(),
        ),
        if (widget.extraControls != null) ...[
          const SizedBox(height: 12),
          widget.extraControls!,
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text('حجم الخط', style: theme.textTheme.titleSmall),
            ),
            Text(
              '${_fontSize.round()}',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.primary,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        Slider(
          value: _fontSize,
          min: widget.minFontSize,
          max: widget.maxFontSize,
          onChanged: (v) => setState(() => _fontSize = v),
        ),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                title: Text(widget.referenceToggleLabel),
                value: _showReference,
                onChanged: (v) => setState(() => _showReference = v),
              ),
              if (hasTranslation) ...[
                const Divider(),
                SwitchListTile(
                  title: const Text('إظهار الترجمة'),
                  value: _showTranslation,
                  onChanged: (v) => setState(() => _showTranslation = v),
                ),
              ],
              const Divider(),
              SwitchListTile(
                title: const Text('توقيع «تطبيق وِرد»'),
                value: _showAppSignature,
                onChanged: (v) => setState(() => _showAppSignature = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: _busy ? null : () => unawaited(_shareCard()),
          icon: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.share_rounded),
          label: Text(_busy ? 'جاري التجهيز...' : 'مشاركة البطاقة (دقة 3×)'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => unawaited(_saveToGallery()),
          icon: const Icon(Icons.download_rounded),
          label: const Text('حفظ في الاستوديو'),
        ),
      ],
    );
  }
}

/// Standalone route screen allowing Adhkar items to open the Shareable Card Studio.
class AdhkarShareCardScreen extends StatelessWidget {
  const AdhkarShareCardScreen({
    super.key,
    required this.dhikrText,
    required this.categoryTitle,
    this.referenceText = '',
  });

  final String dhikrText;
  final String categoryTitle;
  final String referenceText;

  @override
  Widget build(BuildContext context) {
    final fontSize = dhikrText.length > 400
        ? 14.0
        : dhikrText.length > 220
        ? 17.0
        : 20.0;
    return Scaffold(
      appBar: AppBar(title: const Text('استوديو بطاقة الذكر')),
      body: ShareCardStudioView(
        headerLabel: categoryTitle,
        bodyText: dhikrText,
        referenceText: referenceText.isEmpty ? categoryTitle : referenceText,
        shareCaption: '$categoryTitle — تطبيق وِرد',
        filePrefix: 'wird_dhikr_card_',
        initialFontSize: fontSize,
        minFontSize: 12.0,
        maxFontSize: 28.0,
      ),
    );
  }
}

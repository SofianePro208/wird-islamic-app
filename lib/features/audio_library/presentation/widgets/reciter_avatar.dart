import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/wird_theme.dart';
import '../../../quran/domain/audio_entities.dart';
import '../audio_library_providers.dart';

/// Circular reciter portrait with smart local disk caching and a luxurious
/// theme-matched Islamic 8-pointed star emblem fallback so broken image icons
/// can never appear offline or when a remote CDN is unreachable.
class ReciterAvatar extends ConsumerStatefulWidget {
  const ReciterAvatar({
    super.key,
    required this.reciter,
    this.radius = 26,
    this.borderWidth = 1.6,
  });

  final QuranReciter reciter;
  final double radius;
  final double borderWidth;

  @override
  ConsumerState<ReciterAvatar> createState() => _ReciterAvatarState();
}

class _ReciterAvatarState extends ConsumerState<ReciterAvatar> {
  File? _cachedFile;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _loadPortrait();
  }

  @override
  void didUpdateWidget(covariant ReciterAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reciter.id != widget.reciter.id ||
        oldWidget.reciter.portraitUrl != widget.reciter.portraitUrl) {
      _cachedFile = null;
      _failed = false;
      _loadPortrait();
    }
  }

  Future<void> _loadPortrait() async {
    final url = widget.reciter.portraitUrl;
    if (url == null || url.isEmpty) {
      return;
    }
    final cache = ref.read(reciterPortraitCacheProvider);
    final file = await cache.resolvePortrait(widget.reciter);
    if (!mounted) {
      return;
    }
    if (file != null && file.existsSync()) {
      setState(() {
        _cachedFile = file;
        _failed = false;
      });
    } else {
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final size = widget.radius * 2;
    final file = _cachedFile;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: ext.goldAccent.withValues(alpha: 0.72),
          width: widget.borderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.primary.withValues(alpha: 0.14),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipOval(
        child: file != null && !_failed
            ? Image.file(
                file,
                width: size,
                height: size,
                fit: BoxFit.cover,
                cacheWidth: (size * 2).round().clamp(64, 512),
                errorBuilder: (context, error, stackTrace) {
                  return _IslamicMonogramFallback(
                    letter: widget.reciter.initialLetter,
                    radius: widget.radius,
                  );
                },
              )
            : _IslamicMonogramFallback(
                letter: widget.reciter.initialLetter,
                radius: widget.radius,
              ),
      ),
    );
  }
}

class _IslamicMonogramFallback extends StatelessWidget {
  const _IslamicMonogramFallback({required this.letter, required this.radius});

  final String letter;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final ext = context.wirdColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [ext.heroGradientStart, ext.heroGradientEnd],
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(radius * 2),
            painter: _RubElHizbPainter(
              color: ext.goldAccent.withValues(alpha: 0.34),
            ),
          ),
          Text(
            letter,
            style: TextStyle(
              color: const Color(0xFFFFF8E8),
              fontSize: (radius * 0.74).clamp(13.0, 38.0),
              fontWeight: FontWeight.w700,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}

/// Crisp geometric 8-pointed Rub el Hizb emblem painter harmonizing with the active theme.
class _RubElHizbPainter extends CustomPainter {
  const _RubElHizbPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final side = size.shortestSide * 0.56;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.shortestSide * 0.032).clamp(1.0, 2.2);

    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: side,
      height: side,
    );

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.drawRect(rect, paint);
    canvas.rotate(math.pi / 4);
    canvas.drawRect(rect, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RubElHizbPainter oldDelegate) =>
      oldDelegate.color != color;
}

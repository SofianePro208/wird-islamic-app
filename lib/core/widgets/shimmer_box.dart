import 'package:material_ui/material_ui.dart';

import '../../app/theme/wird_design_tokens.dart';

/// Lightweight zero-dependency Material 3 shimmer skeleton that automatically
/// renders a calm static placeholder when Reduce Motion is active.
class ShimmerBox extends StatefulWidget {
  const ShimmerBox({
    super.key,
    this.width,
    this.height = 16,
    this.borderRadius = 12,
    this.shape = BoxShape.rectangle,
  });

  final double? width;
  final double height;
  final double borderRadius;
  final BoxShape shape;

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = WirdDesignTokens.shouldReduceMotion(context);
    if (reduce) {
      _controller?.dispose();
      _controller = null;
    } else {
      _controller ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1350),
      )..repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final baseColor = scheme.surfaceContainerHigh;
    final highlightColor = scheme.surfaceContainerLowest.withValues(alpha: 0.7);
    final controller = _controller;

    final boxDecoration = BoxDecoration(
      shape: widget.shape,
      borderRadius: widget.shape == BoxShape.circle
          ? null
          : BorderRadius.circular(widget.borderRadius),
      color: baseColor,
    );

    if (controller == null) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: boxDecoration,
      );
    }

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final t = controller.value;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            shape: widget.shape,
            borderRadius: widget.shape == BoxShape.circle
                ? null
                : BorderRadius.circular(widget.borderRadius),
            color: Color.lerp(baseColor, highlightColor, t),
          ),
        );
      },
    );
  }
}

/// Calm multi-row shimmer skeleton for lists (Library, Reciters, Search).
class ShimmerListSkeleton extends StatelessWidget {
  const ShimmerListSkeleton({super.key, this.itemCount = 5});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      padding: const EdgeInsets.all(16),
      itemCount: itemCount,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) => const Card(
        child: Padding(
          padding: EdgeInsets.all(14),
          child: Row(
            children: [
              ShimmerBox(width: 44, height: 44, shape: BoxShape.circle),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerBox(width: 160, height: 14, borderRadius: 8),
                    SizedBox(height: 8),
                    ShimmerBox(height: 11, borderRadius: 6),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

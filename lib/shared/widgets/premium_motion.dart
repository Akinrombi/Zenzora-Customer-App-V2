import 'dart:math' as math;
import 'package:flutter/material.dart';

class ShimmerBlock extends StatefulWidget {
  const ShimmerBlock({
    super.key,
    this.width,
    this.height = 14,
    this.radius = 10,
  });
  final double? width;
  final double height;
  final double radius;

  @override
  State<ShimmerBlock> createState() => _ShimmerBlockState();
}

class _ShimmerBlockState extends State<ShimmerBlock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1450),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) => Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.radius),
        gradient: LinearGradient(
          begin: Alignment(-1.5 + 3 * _controller.value, 0),
          end: Alignment(-0.5 + 3 * _controller.value, 0),
          colors: const [
            Color(0xFFE9EEEB),
            Color(0xFFF8FAF9),
            Color(0xFFE9EEEB),
          ],
        ),
      ),
    ),
  );
}

class StoreCardSkeleton extends StatelessWidget {
  const StoreCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(19),
      border: Border.all(color: const Color(0xFFE4EBE7)),
    ),
    child: Row(
      children: [
        const ShimmerBlock(width: 62, height: 62, radius: 18),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              ShimmerBlock(width: 150, height: 15),
              SizedBox(height: 10),
              ShimmerBlock(width: 205, height: 11),
              SizedBox(height: 8),
              ShimmerBlock(width: 90, height: 10),
            ],
          ),
        ),
      ],
    ),
  );
}

class PopInBadge extends StatelessWidget {
  const PopInBadge({super.key, required this.count});
  final int count;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 260),
    transitionBuilder: (child, animation) => ScaleTransition(
      scale: CurvedAnimation(parent: animation, curve: Curves.elasticOut),
      child: child,
    ),
    child: Container(
      key: ValueKey(count),
      constraints: const BoxConstraints(minWidth: 21, minHeight: 21),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: const BoxDecoration(
        color: Color(0xFF0E9F6E), shape: BoxShape.circle,
      ),
      child: Text(
        '$count',
        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900),
      ),
    ),
  );
}

class AnimatedSuccessCheck extends StatefulWidget {
  const AnimatedSuccessCheck({super.key, this.size = 88});
  final double size;

  @override
  State<AnimatedSuccessCheck> createState() => _AnimatedSuccessCheckState();
}

class _AnimatedSuccessCheckState extends State<AnimatedSuccessCheck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 720),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
    child: SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: _SuccessCheckPainter(_controller.value),
        ),
      ),
    ),
  );
}

class _SuccessCheckPainter extends CustomPainter {
  _SuccessCheckPainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.46;
    final circlePaint = Paint()
      ..color = const Color(0xFF0E9F6E).withValues(alpha: progress)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.055;
    canvas.drawCircle(center, radius, circlePaint);
    final path = Path()
      ..moveTo(size.width * 0.27, size.height * 0.52)
      ..lineTo(size.width * 0.44, size.height * 0.68)
      ..lineTo(size.width * 0.75, size.height * 0.34);
    final metric = path.computeMetrics().first;
    final check = metric.extractPath(0, metric.length * progress);
    canvas.drawPath(
      check,
      Paint()
        ..color = const Color(0xFF0E9F6E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.075
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _SuccessCheckPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class PremiumTiltCard extends StatefulWidget {
  const PremiumTiltCard({super.key, required this.child});
  final Widget child;

  @override
  State<PremiumTiltCard> createState() => _PremiumTiltCardState();
}

class _PremiumTiltCardState extends State<PremiumTiltCard> {
  double _x = 0;
  double _y = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onPanUpdate: (details) {
      setState(() {
        _y = (_y + details.delta.dx * 0.003).clamp(-0.07, 0.07).toDouble();
        _x = (_x - details.delta.dy * 0.003).clamp(-0.07, 0.07);
      });
    },
    onPanEnd: (_) => setState(() { _x = 0; _y = 0; }),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0015)
        ..rotateX(_x)
        ..rotateY(_y),
      transformAlignment: Alignment.center,
      child: widget.child,
    ),
  );
}

class AnimatedFavoriteButton extends StatefulWidget {
  const AnimatedFavoriteButton({
    super.key,
    required this.isFavorite,
    required this.onChanged,
  });
  final bool isFavorite;
  final ValueChanged<bool> onChanged;

  @override
  State<AnimatedFavoriteButton> createState() => _AnimatedFavoriteButtonState();
}

class _AnimatedFavoriteButtonState extends State<AnimatedFavoriteButton> {
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: widget.isFavorite ? 'Remove from favourites' : 'Add to favourites',
    onPressed: () => widget.onChanged(!widget.isFavorite),
    icon: AnimatedScale(
      scale: widget.isFavorite ? 1.22 : 1,
      duration: const Duration(milliseconds: 220),
      curve: Curves.elasticOut,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: Icon(
          widget.isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          key: ValueKey(widget.isFavorite),
          color: widget.isFavorite ? const Color(0xFFE54868) : const Color(0xFF66736C),
        ),
      ),
    ),
  );
}

class ShakeOnError extends StatefulWidget {
  const ShakeOnError({super.key, required this.errorKey, required this.child});
  final int errorKey;
  final Widget child;

  @override
  State<ShakeOnError> createState() => _ShakeOnErrorState();
}

class _ShakeOnErrorState extends State<ShakeOnError>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );

  @override
  void didUpdateWidget(covariant ShakeOnError oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.errorKey != widget.errorKey) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) => Transform.translate(
      offset: Offset(math.sin(_controller.value * math.pi * 6) *
          (1 - _controller.value) * 7, 0),
      child: child,
    ),
  );
}

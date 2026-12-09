import 'package:flutter/material.dart';

class AppSkeletonBlock extends StatelessWidget {
  const AppSkeletonBlock(
      {super.key, this.width, required this.height, this.radius = 4});
  final double? width;
  final double height, radius;

  @override
  Widget build(BuildContext context) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
          color: const Color(0xFFE9E5DC),
          borderRadius: BorderRadius.circular(radius)));
}

/// A left-to-right highlight shared by loading placeholders.
class AppSkeletonShimmer extends StatefulWidget {
  const AppSkeletonShimmer({super.key, required this.child});

  final Widget child;

  @override
  State<AppSkeletonShimmer> createState() => _AppSkeletonShimmerState();
}

class _AppSkeletonShimmerState extends State<AppSkeletonShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1400));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) || !TickerMode.of(context)) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) => ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (bounds) {
              final position = _controller.value * 4;
              return LinearGradient(
                begin: Alignment(position - 3, 0),
                end: Alignment(position - 1, 0),
                colors: const [
                  Color(0xFFE9E5DC),
                  Color(0xFFFAF9F6),
                  Color(0xFFE9E5DC),
                ],
                stops: const [0, .5, 1],
              ).createShader(bounds);
            },
            child: child,
          ),
          child: widget.child,
        ),
      );
}

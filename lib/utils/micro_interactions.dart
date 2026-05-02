import 'dart:math' as math;
import 'package:flutter/material.dart';

class MicroInteractions {
  // =============================================
  // 1. THE GLASS SHIMMER - Your favorite effect
  // =============================================
  static Widget glassShimmerCard({
    required Widget child,
    required BuildContext context,
    Color? baseColor,
    double borderRadius = 20,
  }) {
    return StatefulBuilder(
      builder: (context, setState) {
        return MouseRegion(
          onEnter: (_) => setState(() {}),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(borderRadius),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(borderRadius),
              child: Stack(
                children: [
                  // Base layer
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          baseColor ?? const Color(0xFF1a237e),
                          (baseColor ?? const Color(0xFF1a237e)).withOpacity(
                            0.8,
                          ),
                        ],
                      ),
                    ),
                    child: child,
                  ),
                  // Shimmer overlay
                  Positioned.fill(
                    child: _ShimmerEffect(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Colors.white.withOpacity(0.0),
                              Colors.white.withOpacity(0.1),
                              Colors.white.withOpacity(0.3),
                              Colors.white.withOpacity(0.1),
                              Colors.white.withOpacity(0.0),
                            ],
                            stops: const [0.0, 0.3, 0.5, 0.7, 1.0],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // =============================================
  // 2. HOVER GLOW - For buttons and cards
  // =============================================
  static Widget hoverGlow({
    required Widget child,
    required VoidCallback onTap,
    Color glowColor = const Color(0xFFE8453C),
    double elevation = 10,
  }) {
    return StatefulBuilder(
      builder: (context, setState) {
        bool isHovered = false;

        return MouseRegion(
          onEnter: (_) => setState(() => isHovered = true),
          onExit: (_) => setState(() => isHovered = false),
          child: GestureDetector(
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              transform: isHovered
                  ? (Matrix4.identity()..translate(0.0, -4.0))
                  : Matrix4.identity(),
              decoration: BoxDecoration(
                boxShadow: isHovered
                    ? [
                        BoxShadow(
                          color: glowColor.withOpacity(0.4),
                          blurRadius: elevation * 2,
                          spreadRadius: 2,
                        ),
                        BoxShadow(
                          color: glowColor.withOpacity(0.2),
                          blurRadius: elevation,
                          spreadRadius: 1,
                        ),
                      ]
                    : [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
              ),
              child: child,
            ),
          ),
        );
      },
    );
  }

  // =============================================
  // 3. BREATHING ANIMATION - Subtle pulse
  // =============================================
  static Widget breathingContainer({
    required Widget child,
    Duration duration = const Duration(milliseconds: 3000),
  }) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1.0, end: 1.02),
      duration: duration,
      curve: Curves.easeInOut,
      builder: (context, value, child) {
        return Transform.scale(scale: value, child: child);
      },
      onEnd: () {
        // Animation will loop automatically
      },
      child: child,
    );
  }

  // =============================================
  // 4. STAGGERED SLIDE-IN - For lists
  // =============================================
  static Widget staggeredSlideIn({
    required Widget child,
    required int index,
    required AnimationController controller,
    Duration delayPerItem = const Duration(milliseconds: 100),
  }) {
    final Animation<double> animation = CurvedAnimation(
      parent: controller,
      curve: Interval(
        (index * delayPerItem.inMilliseconds) / 1000,
        1.0,
        curve: Curves.easeOutCubic,
      ),
    );

    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, 50 * (1 - animation.value)),
          child: Opacity(opacity: animation.value, child: child),
        );
      },
      child: child,
    );
  }

  // =============================================
  // 5. RIPPLE BUTTON - Material with style
  // =============================================
  static Widget rippleButton({
    Widget? child,
    VoidCallback? onPressed,
    Color? splashColor,
    BorderRadius? borderRadius,
  }) {
    return ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.circular(16),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          splashColor: splashColor ?? Colors.white.withOpacity(0.2),
          highlightColor: Colors.white.withOpacity(0.1),
          child: child,
        ),
      ),
    );
  }

  // =============================================
  // 6. FLOATING ACTION ANIMATION
  // =============================================
  static Widget floatingAnimation({
    required Widget child,
    double amplitude = 10,
    Duration duration = const Duration(milliseconds: 2000),
  }) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: duration,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, math.sin(value * 2 * math.pi) * amplitude),
          child: child,
        );
      },
      child: child,
    );
  }

  // =============================================
  // 7. GRADIENT BORDER ANIMATION
  // =============================================
  static Widget animatedGradientBorder({
    required Widget child,
    required List<Color> colors,
    double borderWidth = 2,
    double borderRadius = 16,
    Duration duration = const Duration(milliseconds: 3000),
  }) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: duration,
      builder: (context, value, child) {
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(borderRadius),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors,
              stops: [value, (value + 0.5) % 1.0, 1.0],
            ),
          ),
          padding: EdgeInsets.all(borderWidth),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(borderRadius - borderWidth),
            child: child,
          ),
        );
      },
      child: child,
    );
  }

  // =============================================
  // 8. PAGE TRANSITION - Smooth navigation
  // =============================================
  static Route smoothPageTransition(Widget page) {
    return PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(0.0, 0.1);
        const end = Offset.zero;
        const curve = Curves.easeOutQuart;

        var tween = Tween(
          begin: begin,
          end: end,
        ).chain(CurveTween(curve: curve));

        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: animation.drive(tween),
            child: child,
          ),
        );
      },
      transitionDuration: const Duration(milliseconds: 400),
    );
  }

  // =============================================
  // 9. PULSE INDICATOR - For important items
  // =============================================
  static Widget pulseIndicator({
    required Widget child,
    Color pulseColor = const Color(0xFFE8453C),
    bool isPulsing = true,
  }) {
    if (!isPulsing) return child;

    return Stack(
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 1.0, end: 1.5),
          duration: const Duration(milliseconds: 1500),
          builder: (context, value, child) {
            return Transform.scale(
              scale: value,
              child: Opacity(
                opacity: 2.0 - value,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: pulseColor.withOpacity(0.3),
                  ),
                ),
              ),
            );
          },
          onEnd: () {},
        ),
        child,
      ],
    );
  }

  // =============================================
  // 10. SKELETON LOADER - For async content
  // =============================================
  static Widget skeletonLoader({
    double width = double.infinity,
    double height = 20,
    BorderRadius? borderRadius,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: borderRadius ?? BorderRadius.circular(8),
        gradient: LinearGradient(
          colors: [
            Colors.grey.shade800,
            Colors.grey.shade700,
            Colors.grey.shade800,
          ],
          stops: const [0.0, 0.5, 1.0],
        ),
      ),
      child: _ShimmerEffect(
        child: Container(
          decoration: BoxDecoration(
            borderRadius: borderRadius ?? BorderRadius.circular(8),
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  // Add these inside the MicroInteractions class

  // =============================================
  // 11. ERROR SHAKE ANIMATION
  // =============================================
  static Widget errorShake({
    required Widget child,
    required bool shouldShake,
    VoidCallback? onShakeComplete,
  }) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: shouldShake ? 1.0 : 0.0),
      duration: const Duration(milliseconds: 500),
      curve: Curves.elasticOut,
      builder: (context, value, child) {
        if (value == 0.0) return child!;

        final shakeOffset = math.sin(value * 4 * math.pi) * 8 * (1 - value);
        return Transform.translate(
          offset: Offset(shakeOffset, 0),
          child: child,
        );
      },
      onEnd: onShakeComplete,
      child: child,
    );
  }

  // =============================================
  // 12. ANIMATED ERROR BORDER
  // =============================================
  static Widget animatedErrorBorder({
    required Widget child,
    required bool hasError,
    String? errorMessage,
    Duration duration = const Duration(milliseconds: 300),
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: duration,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            boxShadow: hasError
                ? [
                    BoxShadow(
                      color: Colors.red.withOpacity(0.2),
                      blurRadius: 8,
                      spreadRadius: 2,
                    ),
                  ]
                : null,
          ),
          child: child,
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          transitionBuilder: (Widget child, Animation<double> animation) {
            return SizeTransition(
              sizeFactor: animation,
              axisAlignment: -1.0,
              child: FadeTransition(opacity: animation, child: child),
            );
          },
          child: hasError && errorMessage != null
              ? Padding(
                  padding: const EdgeInsets.only(top: 8, left: 12),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: Colors.red,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        errorMessage,
                        style: const TextStyle(
                          color: Colors.red,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  // =============================================
  // 13. PREMIUM SNACKBAR
  // =============================================
  static void showPremiumSnackbar({
    required BuildContext context,
    required String message,
    required Color backgroundColor,
    IconData icon = Icons.info_outline_rounded,
    Duration duration = const Duration(seconds: 3),
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: backgroundColor,
        behavior: SnackBarBehavior.floating,
        duration: duration,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(20),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        elevation: 8,
      ),
    );
  }

  // =============================================
  // 14. PULSE ERROR INDICATOR
  // =============================================
  static Widget pulseErrorIndicator({
    required Widget child,
    required bool hasError,
  }) {
    if (!hasError) return child;

    return Stack(
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 1.0, end: 1.3),
          duration: const Duration(milliseconds: 800),
          builder: (context, value, child) {
            return Transform.scale(
              scale: value,
              child: Opacity(
                opacity: 1.3 - value,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.red.withOpacity(0.5),
                      width: 2,
                    ),
                  ),
                ),
              ),
            );
          },
          onEnd: () {},
        ),
        child,
      ],
    );
  }

  // =============================================
  // 15. ANIMATED CHECKMARK (Success)
  // =============================================
  static Widget animatedCheckmark({
    double size = 80,
    Color color = Colors.green,
    Duration duration = const Duration(milliseconds: 600),
  }) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: duration,
      curve: Curves.elasticOut,
      builder: (context, value, child) {
        return Transform.scale(
          scale: value,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Icon(
              Icons.check_rounded,
              color: Colors.white,
              size: size * 0.5,
            ),
          ),
        );
      },
    );
  }
}

// =============================================
// INTERNAL SHIMMER EFFECT WIDGET
// =============================================
class _ShimmerEffect extends StatefulWidget {
  final Widget child;

  const _ShimmerEffect({required this.child});

  @override
  State<_ShimmerEffect> createState() => _ShimmerEffectState();
}

class _ShimmerEffectState extends State<_ShimmerEffect>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return ShaderMask(
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: const [
                Colors.transparent,
                Colors.white,
                Colors.transparent,
              ],
              stops: [
                _controller.value - 0.3,
                _controller.value,
                _controller.value + 0.3,
              ],
            ).createShader(bounds);
          },
          blendMode: BlendMode.srcATop,
          child: widget.child,
        );
      },
    );
  }
}

// =============================================
// ANIMATED NUMBER COUNTER
// =============================================
class AnimatedNumberCounter extends StatelessWidget {
  final double value;
  final TextStyle? style;
  final String prefix;
  final String suffix;
  final Duration duration;
  final Curve curve;

  const AnimatedNumberCounter({
    super.key,
    required this.value,
    this.style,
    this.prefix = '',
    this.suffix = '',
    this.duration = const Duration(milliseconds: 1000),
    this.curve = Curves.easeOutCubic,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: duration,
      curve: curve,
      builder: (context, animatedValue, child) {
        return Text(
          '$prefix${animatedValue.toStringAsFixed(2)}$suffix',
          style: style,
        );
      },
    );
  }
}

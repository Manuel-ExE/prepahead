import 'dart:ui';

import 'package:flutter/material.dart';

import '../app_palette.dart';

class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.color,
    this.borderRadius = 28,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final double borderRadius;

  @override
  Widget build(BuildContext context) => Container(
    margin: margin,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(borderRadius),
      boxShadow: [
        BoxShadow(
          color: AppPalette.ink.withValues(alpha: 0.055),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: color ?? AppPalette.surface.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: AppPalette.outline.withValues(alpha: 0.9),
              width: 1,
            ),
          ),
          child: child,
        ),
      ),
    ),
  );
}

class PlayfulBackground extends StatelessWidget {
  const PlayfulBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppPalette.paper, Color(0xFFF6F4EE)],
          ),
        ),
      ),
      Positioned(
        top: -80,
        right: -46,
        child: _Blob(color: AppPalette.peach.withValues(alpha: 0.38)),
      ),
      Positioned(
        top: 250,
        left: -100,
        child: _Blob(color: AppPalette.sky.withValues(alpha: 0.42)),
      ),
      Positioned(
        bottom: -120,
        right: -40,
        child: _Blob(color: AppPalette.forestSoft.withValues(alpha: 0.48)),
      ),
      child,
    ],
  );
}

class _Blob extends StatelessWidget {
  const _Blob({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: 230,
      height: 230,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    ),
  );
}

class AnimatedEntrance extends StatefulWidget {
  const AnimatedEntrance({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offset = const Offset(0, 0.08),
  });

  final Widget child;
  final Duration delay;
  final Offset offset;

  @override
  State<AnimatedEntrance> createState() => _AnimatedEntranceState();
}

class _AnimatedEntranceState extends State<AnimatedEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    final totalMilliseconds = widget.delay.inMilliseconds + 520;
    final animationStart = widget.delay.inMilliseconds / totalMilliseconds;
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: totalMilliseconds),
    );
    _opacity = CurvedAnimation(
      parent: _controller,
      curve: Interval(animationStart, 1, curve: Curves.easeOut),
    );
    _slide = Tween<Offset>(begin: widget.offset, end: Offset.zero).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Interval(animationStart, 1, curve: Curves.easeOutCubic),
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

class BouncyIcon extends StatelessWidget {
  const BouncyIcon({
    super.key,
    required this.icon,
    this.color = AppPalette.oliveInk,
    this.background = AppPalette.oliveTint,
    this.size = 48,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return _icon();
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.9, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: Curves.elasticOut,
      builder:
          (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
      child: _icon(),
    );
  }

  Widget _icon() => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(size * 0.34),
    ),
    child: Icon(icon, color: color, size: size * 0.5),
  );
}

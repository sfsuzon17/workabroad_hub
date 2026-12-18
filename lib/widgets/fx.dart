import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_theme.dart';

bool _reduceMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Fades and slides its child in the first time it scrolls into view.
class RevealOnScroll extends StatefulWidget {
  const RevealOnScroll({super.key, required this.child, this.delay = 0, this.offset = 28});
  final Widget child;
  final int delay;
  final double offset;

  @override
  State<RevealOnScroll> createState() => _RevealOnScrollState();
}

class _RevealOnScrollState extends State<RevealOnScroll> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  late final Animation<double> _t = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  ScrollPosition? _position;
  bool _shown = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _position?.removeListener(_check);
    _position = Scrollable.maybeOf(context)?.position;
    _position?.addListener(_check);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  void _check() {
    if (_shown || !mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final screen = MediaQuery.sizeOf(context).height;
    if (top < screen * 0.92) {
      _shown = true;
      _position?.removeListener(_check);
      Future.delayed(Duration(milliseconds: widget.delay), () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _position?.removeListener(_check);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_reduceMotion(context)) return widget.child;
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _t.value,
        child: Transform.translate(offset: Offset(0, widget.offset * (1 - _t.value)), child: child),
      ),
    );
  }
}

/// Slowly shifting multi-colour gradient with soft floating blobs. Used as the
/// homepage hero background.
class AnimatedGradientBackground extends StatefulWidget {
  const AnimatedGradientBackground({super.key, this.child});
  final Widget? child;

  @override
  State<AnimatedGradientBackground> createState() => _AnimatedGradientBackgroundState();
}

class _AnimatedGradientBackgroundState extends State<AnimatedGradientBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = dark
        ? const [Color(0xFF0B1024), Color(0xFF1E1B4B), Color(0xFF0C2340)]
        : const [Color(0xFF1E1B4B), Color(0xFF1D4ED8), Color(0xFF0E7490)];
    final blobs = const [Palette.pink, Palette.cyan, Palette.amber, Palette.violet];
    if (_reduceMotion(context)) {
      return DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: base)), child: widget.child);
    }
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = _c.value * 2 * math.pi;
        return Stack(fit: StackFit.passthrough, children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment(math.cos(t), math.sin(t)),
                  end: Alignment(-math.cos(t), -math.sin(t)),
                  colors: base,
                ),
              ),
            ),
          ),
          for (var i = 0; i < blobs.length; i++)
            Positioned.fill(
              child: Align(
                alignment: Alignment(
                  math.sin(t + i * 1.7) * 0.9,
                  math.cos(t * 0.8 + i * 2.1) * 0.8,
                ),
                child: IgnorePointer(
                  child: Container(
                    width: 260,
                    height: 260,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [
                        blobs[i].withValues(alpha: dark ? 0.30 : 0.38),
                        blobs[i].withValues(alpha: 0),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ?child,
        ]);
      },
    );
  }
}

/// Text that cycles through [words] with a slide/fade animation.
class RotatingWords extends StatefulWidget {
  const RotatingWords({super.key, required this.words, required this.style, this.interval = const Duration(milliseconds: 2400)});
  final List<String> words;
  final TextStyle style;
  final Duration interval;

  @override
  State<RotatingWords> createState() => _RotatingWordsState();
}

class _RotatingWordsState extends State<RotatingWords> {
  int _i = 0;
  bool _running = true;

  @override
  void initState() {
    super.initState();
    _tick();
  }

  Future<void> _tick() async {
    while (_running) {
      await Future.delayed(widget.interval);
      if (!mounted || !_running) return;
      setState(() => _i = (_i + 1) % (widget.words.isEmpty ? 1 : widget.words.length));
    }
  }

  @override
  void dispose() {
    _running = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.words.isEmpty) return const SizedBox.shrink();
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.4), end: Offset.zero).animate(anim),
          child: child,
        ),
      ),
      child: ShaderMask(
        key: ValueKey(_i),
        shaderCallback: (rect) => const LinearGradient(colors: [Color(0xFFFDE68A), Color(0xFFF9A8D4), Color(0xFF67E8F9)]).createShader(rect),
        child: Text(widget.words[_i % widget.words.length], style: widget.style.copyWith(color: Colors.white)),
      ),
    );
  }
}

/// Animated loading placeholder.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});
  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = context.appColors.border;
    final light = context.colors.surface;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (rect) => LinearGradient(
          colors: [base, light, base],
          stops: const [0.25, 0.5, 0.75],
          begin: Alignment(-1.5 + 3 * _c.value, 0),
          end: Alignment(-0.5 + 3 * _c.value, 0),
        ).createShader(rect),
        child: child,
      ),
    );
  }
}

/// Grey skeleton of job cards shown while jobs load.
class JobGridSkeleton extends StatelessWidget {
  const JobGridSkeleton({super.key, this.count = 6});
  final int count;

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(color: context.appColors.border, borderRadius: BorderRadius.circular(6)),
        );
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 1050 ? 3 : (c.maxWidth >= 680 ? 2 : 1);
      final w = (c.maxWidth - 16 * (cols - 1)) / cols;
      return Shimmer(
        child: Wrap(spacing: 16, runSpacing: 16, children: [
          for (var i = 0; i < count; i++)
            Container(
              width: w,
              height: 168,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.colors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.appColors.border),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [bar(44, 44), const SizedBox(width: 12), Expanded(child: bar(double.infinity, 16))]),
                const SizedBox(height: 16),
                bar(120, 12),
                const SizedBox(height: 10),
                bar(180, 12),
                const Spacer(),
                bar(90, 14),
              ]),
            ),
        ]),
      );
    });
  }
}

/// Filled button with a gradient and a gentle hover glow.
class GradientButton extends StatefulWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.gradient = Palette.brand,
    this.busy = false,
    this.height = 48,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Gradient gradient;
  final bool busy;
  final double height;

  @override
  State<GradientButton> createState() => _GradientButtonState();
}

class _GradientButtonState extends State<GradientButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.busy;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedScale(
        scale: _hover && enabled ? 1.03 : 1,
        duration: const Duration(milliseconds: 150),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: enabled ? 1 : 0.55,
          child: Container(
            height: widget.height,
            decoration: BoxDecoration(
              gradient: widget.gradient,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Palette.indigo.withValues(alpha: _hover && enabled ? 0.45 : 0.25),
                  blurRadius: _hover ? 20 : 10,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: enabled ? widget.onPressed : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (widget.busy)
                      const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    else if (widget.icon != null)
                      Icon(widget.icon, color: Colors.white, size: 19),
                    if (widget.busy || widget.icon != null) const SizedBox(width: 8),
                    Text(widget.label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round icon on a coloured gradient, used for categories and features.
class GradientIcon extends StatelessWidget {
  const GradientIcon({super.key, required this.icon, required this.gradient, this.size = 50});
  final IconData icon;
  final Gradient gradient;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: gradient,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.5),
    );
  }
}

/// Small rounded label, e.g. "NEW" or "Closing soon".
class PillBadge extends StatelessWidget {
  const PillBadge({super.key, required this.label, required this.color, this.icon});
  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 12, color: Colors.white), const SizedBox(width: 3)],
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.3)),
      ]),
    );
  }
}

/// Tappable 0–5 star rating.
class StarRating extends StatelessWidget {
  const StarRating({super.key, required this.value, this.onChanged, this.size = 20});
  final int value;
  final ValueChanged<int>? onChanged;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 1; i <= 5; i++)
        InkWell(
          customBorder: const CircleBorder(),
          onTap: onChanged == null ? null : () => onChanged!(i == value ? 0 : i),
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 160),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Icon(
                i <= value ? Icons.star_rounded : Icons.star_outline_rounded,
                key: ValueKey(i <= value),
                size: size,
                color: i <= value ? Palette.amber : context.appColors.muted,
              ),
            ),
          ),
        ),
    ]);
  }
}

import 'package:flutter/material.dart';

import 'window_chrome.dart';

const cyan = Color(0xFF00F0FF);
const magenta = Color(0xFFFF2BD6);
const violet = Color(0xFF7B5CFF);
const night = Color(0xFF05060F);

ThemeData neonTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: cyan, brightness: Brightness.dark)
      .copyWith(primary: cyan, secondary: magenta, surface: night);
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: cyan.withValues(alpha: .35)),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white.withValues(alpha: .05),
      enabledBorder: border,
      focusedBorder: border.copyWith(borderSide: const BorderSide(color: cyan, width: 1.6)),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbVisibility: WidgetStatePropertyAll(isDesktop),
      interactive: true,
      radius: const Radius.circular(8),
      crossAxisMargin: 2,
      thickness: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.hovered) || s.contains(WidgetState.dragged) ? 11 : 6),
      thumbColor: WidgetStateProperty.resolveWith((s) {
        if (s.contains(WidgetState.dragged)) return magenta;
        return s.contains(WidgetState.hovered) ? cyan : violet.withValues(alpha: .8);
      }),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: night.withValues(alpha: .85),
      indicatorColor: violet.withValues(alpha: .45),
    ),
  );
}

/// Animated perspective grid with two soft glows, painted behind every screen.
class NeonBackground extends StatefulWidget {
  const NeonBackground({super.key, required this.child});
  final Widget child;

  @override
  State<NeonBackground> createState() => _NeonBackgroundState();
}

class _NeonBackgroundState extends State<NeonBackground> with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(vsync: this, duration: const Duration(seconds: 4));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respect the system "reduce motion" setting.
    if (MediaQuery.disableAnimationsOf(context)) {
      _anim.stop();
    } else if (!_anim.isAnimating) {
      _anim.repeat();
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: night,
        child: Stack(fit: StackFit.expand, children: [
          RepaintBoundary(child: CustomPaint(painter: _GridPainter(_anim))),
          widget.child,
        ]),
      );
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.t) : super(repaint: t);
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    void glow(Offset center, Color color) {
      final rect = Rect.fromCircle(center: center, radius: size.shortestSide * .8);
      canvas.drawCircle(
        center,
        rect.width / 2,
        Paint()
          ..shader = RadialGradient(colors: [color.withValues(alpha: .22), Colors.transparent])
              .createShader(rect),
      );
    }

    glow(Offset(0, size.height * .1), violet);
    glow(Offset(size.width, size.height * .7), magenta);

    final line = Paint()..color = cyan.withValues(alpha: .12);
    final horizon = size.height * .55;
    for (var i = 0; i < 14; i++) {
      final p = (i + t.value) / 14;
      final y = horizon + (size.height - horizon) * p * p;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    for (var i = -10; i <= 10; i++) {
      canvas.drawLine(
        Offset(size.width / 2 + i * size.width * .03, horizon),
        Offset(size.width / 2 + i * size.width * .22, size.height),
        line,
      );
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => false;
}

/// Translucent panel with a glowing gradient edge.
class GlassCard extends StatelessWidget {
  const GlassCard({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(1.2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [cyan.withValues(alpha: .7), violet.withValues(alpha: .15), magenta.withValues(alpha: .6)],
          ),
          boxShadow: [BoxShadow(color: violet.withValues(alpha: .18), blurRadius: 18)],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: Material(
            color: night.withValues(alpha: .82),
            child: InkWell(onTap: onTap, child: child),
          ),
        ),
      );
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import 'theme.dart';

bool get isDesktop =>
    !kIsWeb &&
    const {TargetPlatform.windows, TargetPlatform.linux, TargetPlatform.macOS}
        .contains(defaultTargetPlatform);

/// Hides the system title bar. Does nothing on phones and the web.
Future<void> initWindow() async {
  if (!isDesktop) return;
  await windowManager.ensureInitialized();
  const options = WindowOptions(
    size: Size(1200, 800),
    minimumSize: Size(420, 560),
    center: true,
    title: 'NeonTube',
    titleBarStyle: TitleBarStyle.hidden,
    windowButtonVisibility: false, // macOS traffic lights
  );
  windowManager.waitUntilReadyToShow(options, () async {
    await windowManager.show();
    await windowManager.focus();
  });
}

/// Puts the custom title strip above every screen.
class WindowFrame extends StatelessWidget {
  const WindowFrame({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!isDesktop) return child;
    final frame = Column(children: [
      const _TitleBar(),
      Expanded(child: child),
    ]);
    // Linux loses the resize borders together with the title bar.
    return defaultTargetPlatform == TargetPlatform.linux ? DragToResizeArea(child: frame) : frame;
  }
}

class _TitleBar extends StatefulWidget {
  const _TitleBar();

  @override
  State<_TitleBar> createState() => _TitleBarState();
}

class _TitleBarState extends State<_TitleBar> with WindowListener {
  bool _maximized = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    windowManager.isMaximized().then((value) {
      if (mounted) setState(() => _maximized = value);
    });
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowMaximize() => setState(() => _maximized = true);

  @override
  void onWindowUnmaximize() => setState(() => _maximized = false);

  @override
  Widget build(BuildContext context) => Material(
        color: night,
        child: Container(
          height: 40,
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: cyan.withValues(alpha: .3))),
          ),
          child: Row(children: [
            // Drag to move; double-click to maximize.
            const Expanded(
              child: DragToMoveArea(
                child: SizedBox.expand(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.only(left: 16),
                      child: Text(
                        'NEONTUBE',
                        style: TextStyle(
                          color: cyan,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 4,
                          shadows: [Shadow(color: cyan, blurRadius: 12)],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            _WindowButton('Minimize', Icons.remove, cyan, windowManager.minimize),
            _WindowButton(
              _maximized ? 'Restore' : 'Maximize',
              _maximized ? Icons.filter_none : Icons.crop_square,
              violet,
              () => _maximized ? windowManager.unmaximize() : windowManager.maximize(),
            ),
            _WindowButton('Close', Icons.close, magenta, windowManager.close),
            const SizedBox(width: 6),
          ]),
        ),
      );
}

/// Glows in its own color on hover. No Tooltip: this sits outside the Navigator.
class _WindowButton extends StatefulWidget {
  const _WindowButton(this.label, this.icon, this.color, this.onTap);
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  State<_WindowButton> createState() => _WindowButtonState();
}

class _WindowButtonState extends State<_WindowButton> {
  bool _active = false;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: widget.label,
        child: InkWell(
          onTap: widget.onTap,
          onHover: (value) => setState(() => _active = value),
          borderRadius: BorderRadius.circular(8),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 36,
            height: 28,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: widget.color.withValues(alpha: _active ? .25 : .05),
              border: Border.all(color: widget.color.withValues(alpha: _active ? 1 : .45)),
              boxShadow: [if (_active) BoxShadow(color: widget.color.withValues(alpha: .6), blurRadius: 10)],
            ),
            child: Icon(widget.icon, size: 16, color: widget.color),
          ),
        ),
      );
}

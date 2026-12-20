import 'package:flutter/material.dart';
import '../theme/reskue_theme.dart';

class HoldSosButton extends StatefulWidget {
  final bool locked;
  final bool isTest;
  final String? subtitle;
  final VoidCallback onTriggered;
  final VoidCallback? onLockedTap;

  const HoldSosButton({
    super.key,
    required this.locked,
    required this.onTriggered,
    this.isTest = false,
    this.subtitle,
    this.onLockedTap,
  });

  @override
  State<HoldSosButton> createState() => _HoldSosButtonState();
}

class _HoldSosButtonState extends State<HoldSosButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 1500),
        )..addStatusListener((AnimationStatus status) {
          if (status == AnimationStatus.completed) {
            _controller.reset();
            widget.onTriggered();
          }
        });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onPointerDown(PointerDownEvent _) {
    if (widget.locked) {
      widget.onLockedTap?.call();
      return;
    }
    _controller.forward(from: 0);
  }

  void _onPointerUp(PointerUpEvent _) {
    if (_controller.isAnimating) {
      _controller.reset();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Listener(
      onPointerDown: _onPointerDown,
      onPointerUp: _onPointerUp,
      onPointerCancel: (_) => _controller.reset(),
      child: SizedBox(
        width: 196,
        height: 196,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            SizedBox(
              width: 196,
              height: 196,
              child: AnimatedBuilder(
                animation: _controller,
                builder: (BuildContext context, Widget? _) {
                  return CircularProgressIndicator(
                    value: _controller.value > 0 ? _controller.value : null,
                    strokeWidth: 4,
                    backgroundColor: isDark
                        ? ReskueColors.lineDark
                        : ReskueColors.lineLight,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      _controller.value > 0
                          ? (isDark
                                ? ReskueColors.alertDark
                                : ReskueColors.alertMaroon)
                          : (isDark
                                ? ReskueColors.alertDark.withValues(alpha: 0.25)
                                : ReskueColors.alertMaroon.withValues(
                                    alpha: 0.2,
                                  )),
                    ),
                  );
                },
              ),
            ),
            Container(
              width: 168,
              height: 168,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: const Alignment(-0.35, -0.35),
                  radius: 0.92,
                  colors: <Color>[
                    const Color(0xFF9A2A34),
                    isDark ? ReskueColors.alertDark : ReskueColors.alertMaroon,
                    ReskueColors.alertPressed,
                  ],
                ),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x4D7A1B24),
                    blurRadius: 26,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Text(
                    'HELP',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 22,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.isTest ? 'Test SOS' : 'Hold 1.5 s',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (widget.locked)
              Container(
                width: 168,
                height: 168,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: (isDark ? Colors.black : Colors.white).withValues(
                    alpha: 0.52,
                  ),
                ),
                child: Icon(
                  Icons.lock_outline,
                  size: 34,
                  color: isDark
                      ? ReskueColors.textDark
                      : ReskueColors.textLight,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

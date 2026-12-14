import 'package:flutter/material.dart';
import '../theme/reskue_theme.dart';

class HoldSosButton extends StatefulWidget {
  final bool locked;
  final bool isTest;
  final VoidCallback onTriggered;
  final VoidCallback? onLockedTap;

  const HoldSosButton({
    super.key,
    required this.locked,
    required this.onTriggered,
    this.isTest = false,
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
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..addStatusListener((status) {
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
    final button = SizedBox(
      width: 154,
      height: 154,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return SizedBox(
                width: 154,
                height: 154,
                child: CircularProgressIndicator(
                  value: _controller.value > 0 ? _controller.value : null,
                  strokeWidth: 3.5,
                  backgroundColor: ReskueColors.lineLight,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    _controller.value > 0
                        ? ReskueColors.alertMaroon
                        : ReskueColors.alertMaroon.withValues(alpha: 0.2),
                  ),
                ),
              );
            },
          ),
          Container(
            width: 132,
            height: 132,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                center: Alignment(-0.35, -0.35),
                radius: 0.9,
                colors: [
                  Color(0xFF9A2A34),
                  ReskueColors.alertMaroon,
                  ReskueColors.alertPressed,
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: Color(0x4D7A1B24),
                  blurRadius: 24,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'HELP',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
                Text(
                  widget.isTest ? 'Test' : 'Hold 1.5 s',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          if (widget.locked)
            Container(
              width: 132,
              height: 132,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.55),
              ),
              child: const Icon(Icons.lock_outline, size: 30, color: ReskueColors.textLight),
            ),
        ],
      ),
    );

    return Listener(
      onPointerDown: _onPointerDown,
      onPointerUp: _onPointerUp,
      onPointerCancel: (_) => _controller.reset(),
      child: button,
    );
  }
}

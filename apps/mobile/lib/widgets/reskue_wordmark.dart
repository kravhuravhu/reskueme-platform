import 'package:flutter/material.dart';
import '../theme/reskue_theme.dart';

class ReskueWordmark extends StatelessWidget {
  final double fontSize;
  const ReskueWordmark({super.key, this.fontSize = 18});

  @override
  Widget build(BuildContext context) {
    final baseStyle = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.3,
      color: Theme.of(context).colorScheme.onSurface,
    );

    return RichText(
      text: TextSpan(
        style: baseStyle,
        children: const [
          TextSpan(text: 'Res'),
          TextSpan(
            text: 'k',
            style: TextStyle(color: ReskueColors.alertMaroon),
          ),
          TextSpan(text: 'ueMe'),
        ],
      ),
    );
  }
}

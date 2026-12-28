import 'package:flutter/material.dart';

import '../../../core/theme/colors.dart';
import '../../../core/theme/panda_theme.dart';

/// A thick bar that fills up, with its label inside.
class ClickerBar extends StatelessWidget {
  const ClickerBar({super.key, required this.label, required this.value, required this.gradient});
  final String label;
  final double value;
  final Gradient gradient;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: SizedBox(
      height: 26,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: context.panda.line),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: value.clamp(0, 1),
            child: DecoratedBox(decoration: BoxDecoration(gradient: gradient)),
          ),
          Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.panda.surface.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: TextScaler.noScaling,
                  style: PandaText.captionStrong,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

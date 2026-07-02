import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../config/theme_constants.dart';

/// The brand mark: a teal rounded square holding a white clock — "knowing
/// what comes next". Mirrors brand/logo-mark.svg so the app matches the
/// website and email lockups (replaces the old ✅ emoji stand-in).
class BrandLogo extends StatelessWidget {
  final double size;

  const BrandLogo({super.key, this.size = 48});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.brandPrimary,
        borderRadius: BorderRadius.circular(size * 0.25),
      ),
      child: Icon(
        LucideIcons.clock,
        color: Colors.white,
        size: size * 0.56,
      ),
    );
  }
}

/// The full lockup: mark plus the two-tone "Routine Ready" wordmark.
class BrandLockup extends StatelessWidget {
  final double markSize;
  final double fontSize;
  final Axis direction;

  const BrandLockup({
    super.key,
    this.markSize = 56,
    this.fontSize = 28,
    this.direction = Axis.vertical,
  });

  @override
  Widget build(BuildContext context) {
    final wordmark = Text.rich(
      TextSpan(
        children: [
          const TextSpan(
            text: 'Routine ',
            style: TextStyle(color: AppColors.brandText),
          ),
          TextSpan(
            text: 'Ready',
            style: const TextStyle(color: AppColors.brandPrimary),
          ),
        ],
      ),
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      ),
    );

    if (direction == Axis.horizontal) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BrandLogo(size: markSize),
          const SizedBox(width: AppSpace.x3),
          wordmark,
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrandLogo(size: markSize),
        const SizedBox(height: AppSpace.x4),
        wordmark,
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../config/theme_constants.dart';

/// The brand mark: a rounded square holding a clock — "knowing what comes
/// next". Mirrors brand/logo-mark.svg. On light grounds it's teal with a
/// white clock; set [onDark] for ink-teal surfaces (white square, teal clock).
class BrandLogo extends StatelessWidget {
  final double size;
  final bool onDark;

  const BrandLogo({super.key, this.size = 48, this.onDark = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: onDark ? Colors.white : AppColors.brandPrimary,
        borderRadius: BorderRadius.circular(size * 0.25),
        boxShadow: onDark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Icon(
        LucideIcons.clock,
        color: onDark ? AppColors.brandPrimary : Colors.white,
        size: size * 0.56,
      ),
    );
  }
}

/// The full lockup: mark plus the two-tone "Routine Ready" wordmark set in
/// the brand serif.
class BrandLockup extends StatelessWidget {
  final double markSize;
  final double fontSize;
  final Axis direction;
  final bool onDark;

  const BrandLockup({
    super.key,
    this.markSize = 56,
    this.fontSize = 28,
    this.direction = Axis.vertical,
    this.onDark = false,
  });

  @override
  Widget build(BuildContext context) {
    final wordmark = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: 'Routine ',
            style: TextStyle(
              color: onDark ? Colors.white : AppColors.brandText,
            ),
          ),
          TextSpan(
            text: 'Ready',
            style: TextStyle(
              color: onDark
                  ? AppColors.brandPrimaryMid
                  : AppColors.brandPrimary,
            ),
          ),
        ],
      ),
      style: TextStyle(
        fontFamily: kSerifFont,
        fontSize: fontSize,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.5,
      ),
    );

    if (direction == Axis.horizontal) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BrandLogo(size: markSize, onDark: onDark),
          const SizedBox(width: AppSpace.x3),
          wordmark,
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrandLogo(size: markSize, onDark: onDark),
        const SizedBox(height: AppSpace.x4),
        wordmark,
      ],
    );
  }
}

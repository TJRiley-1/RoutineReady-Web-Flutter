import 'package:flutter/material.dart';
import '../../models/display_settings.dart';
import '../../models/theme_config.dart';
import '../../utils/theme_utils.dart';
import 'clock_widget.dart';
import 'day_of_week_bar.dart';

/// Wraps [child] with the top-of-display banners: the Monday–Friday day bar
/// (always the very top, per [DisplaySettings.showDayBar]) and the live-clock
/// banner above or below the schedule, per [DisplaySettings.showClock] and
/// [DisplaySettings.clockPosition]. When both are off, [child] is returned
/// unchanged. Used by the horizontal and multi-row displays (auto-pan composes
/// its own top/bottom banners directly).
Widget wrapWithClockBanner({
  required DisplaySettings settings,
  required ThemeConfig theme,
  required Widget child,
}) {
  if (!settings.showClock && !settings.showDayBar) return child;

  final isTop = settings.clockPosition != 'bottom';
  final clockBar = settings.showClock
      ? BannerBar(
          theme: theme,
          height:
              isTop ? settings.topBannerHeight : settings.bottomBannerHeight,
          showClock: true,
          isTop: isTop,
        )
      : null;

  return Column(
    children: [
      if (settings.showDayBar)
        DayOfWeekBar(theme: theme, height: settings.dayBarHeight),
      if (clockBar != null && isTop) clockBar,
      Expanded(child: child),
      if (clockBar != null && !isTop) clockBar,
    ],
  );
}

class BannerBar extends StatelessWidget {
  final String? imageUrl;
  final int height;
  final ThemeConfig theme;
  final bool showClock;
  final bool isTop;

  const BannerBar({
    super.key,
    this.imageUrl,
    required this.height,
    required this.theme,
    this.showClock = false,
    this.isTop = true,
  });

  @override
  Widget build(BuildContext context) {
    if (imageUrl == null && !showClock) return const SizedBox.shrink();

    final color1 = parseHexColor(theme.cardBorderColor);
    final color2 = theme.cardBorderColorAlt != null
        ? parseHexColor(theme.cardBorderColorAlt!)
        : color1;

    return Container(
      height: height.toDouble(),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isTop ? [color1, color2] : [color2, color1],
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (imageUrl != null)
            Image.network(
              imageUrl!,
              height: height.toDouble(),
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          if (showClock) ...[
            if (imageUrl != null) const SizedBox(width: 32),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const ClockWidget(
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

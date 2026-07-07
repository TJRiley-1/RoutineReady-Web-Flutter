import 'package:flutter/material.dart';
import '../../models/theme_config.dart';
import '../../utils/theme_utils.dart';

/// Monday–Friday strip shown at the very top of the display when
/// [DisplaySettings.showDayBar] is on. Today is highlighted with the theme's
/// card-border gradient and glow; on weekends no day is highlighted
/// (weekday-only for now).
class DayOfWeekBar extends StatelessWidget {
  final ThemeConfig theme;
  final int height;

  static const _days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
  ];

  const DayOfWeekBar({
    super.key,
    required this.theme,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now().weekday; // 1 = Monday … 7 = Sunday
    final color1 = parseHexColor(theme.cardBorderColor);
    final color2 = theme.cardBorderColorAlt != null
        ? parseHexColor(theme.cardBorderColorAlt!)
        : color1;
    final glowColor = parseHexColor(theme.currentGlowColor);

    final h = height.toDouble();
    final fontSize = (h * 0.42).clamp(14.0, 34.0);

    return SizedBox(
      height: h,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: h * 0.12),
        child: Row(
          children: [
            for (var i = 0; i < _days.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(
                child: _DayCell(
                  label: theme.fontTransform == 'uppercase'
                      ? _days[i].toUpperCase()
                      : _days[i],
                  isToday: today == i + 1,
                  color1: color1,
                  color2: color2,
                  glowColor: glowColor,
                  theme: theme,
                  fontSize: fontSize,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  final String label;
  final bool isToday;
  final Color color1;
  final Color color2;
  final Color glowColor;
  final ThemeConfig theme;
  final double fontSize;

  const _DayCell({
    required this.label,
    required this.isToday,
    required this.color1,
    required this.color2,
    required this.glowColor,
    required this.theme,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: isToday ? LinearGradient(colors: [color1, color2]) : null,
        color: isToday ? null : color1.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        boxShadow: isToday
            ? [
                BoxShadow(
                  color: glowColor.withValues(alpha: 0.5),
                  blurRadius: 12,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: getThemeTextStyle(theme, fontSize).copyWith(
          color: isToday
              ? Colors.white
              : const Color(0xFF1C2B2A).withValues(alpha: 0.55),
          fontWeight: isToday ? FontWeight.bold : null,
        ),
      ),
    );
  }
}

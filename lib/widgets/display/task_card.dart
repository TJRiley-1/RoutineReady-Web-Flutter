import 'package:flutter/material.dart';
import '../../config/motion_constants.dart';
import '../../data/icon_library.dart';
import '../../models/task.dart';
import '../../models/theme_config.dart';
import '../../utils/theme_utils.dart';

class TaskCard extends StatelessWidget {
  final Task task;
  final ThemeConfig theme;
  final bool isCurrent;
  final bool isPast;
  final int index;
  final double? overrideWidth;
  final double? overrideHeight;

  const TaskCard({
    super.key,
    required this.task,
    required this.theme,
    this.isCurrent = false,
    this.isPast = false,
    this.index = 0,
    this.overrideWidth,
    this.overrideHeight,
  });

  @override
  Widget build(BuildContext context) {
    final taskWidth = overrideWidth ?? task.width.toDouble();
    final taskHeight = overrideHeight ?? task.height.toDouble();

    final borderColor = theme.cardBorderColorAlt != null && index % 2 == 1
        ? parseHexColor(theme.cardBorderColorAlt!)
        : parseHexColor(theme.cardBorderColor);

    final borderWidth = theme.borderWidthValue;

    Color bgColor;
    if (isCurrent) {
      bgColor = parseColorString(theme.currentBgOverlay);
    } else if (isPast) {
      bgColor = const Color(0xFFF1F0EC); // warm grey — done, quietly parked
    } else {
      bgColor = parseHexColor(theme.cardBgColor);
    }

    final effectiveBorderWidth =
        isCurrent && theme.currentBorderEnhance ? borderWidth * 1.5 : borderWidth;
    final effectiveBorderColor = isCurrent && theme.currentBorderEnhance
        ? parseHexColor(theme.currentGlowColor)
        : borderColor;

    final iconSize = (taskWidth * 0.5).clamp(24.0, 80.0);
    final fontSize = (taskWidth / 5).clamp(12.0, 36.0);
    // Higher floor than the title ratio suggests — durations must stay
    // readable from across the classroom.
    final durationFontSize = (taskWidth / 10).clamp(14.0, 22.0);

    final iconData = getIconData(task.icon);

    return AnimatedContainer(
      duration: DisplayMotion.cardState,
      curve: DisplayMotion.calm,
      width: taskWidth,
      constraints: BoxConstraints(minHeight: taskHeight),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(theme.borderRadius),
        border: Border.all(
          color: effectiveBorderColor,
          width: effectiveBorderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: isCurrent
                ? parseHexColor(theme.currentGlowColor).withValues(alpha: 0.4)
                : Colors.black.withValues(alpha: 0.08),
            blurRadius: isCurrent ? 30 : 14,
            spreadRadius: isCurrent ? 2 : 0,
            offset: isCurrent ? Offset.zero : const Offset(0, 4),
          ),
        ],
      ),
      child: AnimatedOpacity(
        duration: DisplayMotion.cardState,
        curve: DisplayMotion.calm,
        opacity: isPast ? 0.6 : 1.0,
        child: AnimatedScale(
          duration: DisplayMotion.cardState,
          curve: DisplayMotion.calm,
          scale: isCurrent ? 1.05 : 1.0,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (task.type == 'image' && task.imageUrl != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      task.imageUrl!,
                      width: (taskWidth * 0.7).clamp(0, 128),
                      height: (taskHeight * 0.6).clamp(0, 128),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Icon(
                        Icons.image_not_supported,
                        size: iconSize,
                        color: Colors.grey,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ] else ...[
                  if (iconData != null) ...[
                    // Icon sits in a soft tinted medallion so it reads as a
                    // picture-symbol from a distance, not a stray glyph.
                    Container(
                      padding: EdgeInsets.all(iconSize * 0.18),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: parseHexColor(theme.cardBorderColor)
                            .withValues(alpha: 0.12),
                      ),
                      child: Icon(
                        iconData,
                        size: iconSize * 0.8,
                        color: parseHexColor(theme.cardBorderColor),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    theme.fontTransform == 'uppercase'
                        ? task.content.toUpperCase()
                        : task.content,
                    textAlign: TextAlign.center,
                    style: getThemeTextStyle(theme, fontSize).copyWith(
                      color: const Color(0xFF1C2B2A),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0x121C2B2A),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${task.duration} min',
                    style: TextStyle(
                      fontSize: durationFontSize,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF3E4C4A),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

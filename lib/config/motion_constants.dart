import 'package:flutter/animation.dart';

/// Motion tokens for the teacher-facing admin panel.
///
/// Admin motion is quick, quiet, and purposeful: state changes and
/// micro-interactions only. No attention-seeking loops.
class AdminMotion {
  AdminMotion._();

  static const Duration press = Duration(milliseconds: 120);
  static const Duration state = Duration(milliseconds: 180);
  static const Duration sheet = Duration(milliseconds: 240);
  static const Duration skeletonLoop = Duration(milliseconds: 1200);

  static const Curve ease = Cubic(0.2, 0, 0, 1);
}

/// Motion tokens for the child-facing classroom display.
///
/// The display treats itself as reduced-motion by default, regardless of the
/// OS setting. Full charter in DISPLAY_MOTION.md; the short version:
///  - nothing animates in under [minimum]
///  - every moving pixel encodes elapsed time (progress, the mascot's walk,
///    one crossfade per task change) — nothing moves to decorate
///  - at most one element per region of attention is in motion at a time
///  - easing is [calm] or linear only: no overshoot, elastic, or bounce
class DisplayMotion {
  DisplayMotion._();

  /// Floor for any animated change on the display surface.
  static const Duration minimum = Duration(milliseconds: 500);

  /// Progress fill / sprite position updates (matches the 500ms poll tick).
  static const Duration progressTick = Duration(milliseconds: 500);

  /// Card state change (current/past) colour and opacity ramps.
  static const Duration cardState = Duration(milliseconds: 1000);

  /// Task-change crossfade (auto-pan current/next panels).
  static const Duration crossfade = Duration(milliseconds: 1200);

  /// Auto-scroll to the current task (horizontal mode).
  static const Duration scroll = Duration(milliseconds: 800);

  /// The only sanctioned easing besides linear.
  static const Curve calm = Curves.easeInOutSine;
}

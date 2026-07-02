# Display Motion Charter

The classroom display is watched by children — many of them autistic learners
for whom sudden movement is a source of anxiety, not delight. Every animation
on the display surface must follow these rules. The enforcing constants live
in `lib/config/motion_constants.dart` (`DisplayMotion`); use them instead of
inline durations/curves in any file under `lib/screens/display/` or
`lib/widgets/display/`.

## The rules

1. **Nothing sudden.** No animation shorter than `DisplayMotion.minimum`
   (500ms). Task-change crossfades run at `DisplayMotion.crossfade` (1200ms).
   Card state changes (current/past) ramp over `DisplayMotion.cardState`
   (1000ms).

2. **Motion encodes time, only.** Every moving pixel must communicate elapsed
   time: the progress fill, the mascot walking its road, the once-per-task
   crossfade, the fading of a finished task. Nothing moves to decorate,
   attract attention, or add novelty.

3. **One mover per region.** At any moment, at most one element in a child's
   field of attention is in motion — the sprite *or* the progress dot on a
   given transition, never both (multi-row already enforces this via
   `showSprite`).

4. **Calm easing only.** `DisplayMotion.calm` (`Curves.easeInOutSine`) or
   linear. Never elastic, bounce, overshoot, or any curve that reverses
   direction. Scale changes stay within 1.0–1.05.

5. **Reduced-motion by default.** The display treats itself as
   reduced-motion regardless of the OS setting. These rules are the reduced
   set — there is no "full motion" mode to fall back from.

## Sanctioned motion inventory

| Element | Motion | Duration |
|---|---|---|
| Progress line fill | width tween per poll tick | 500ms linear |
| Progress dot | position tween per poll tick | 500ms linear |
| Mascot sprite | position tween along its fixed road | 500ms linear (continuous real-time path) |
| Task card state | colour/opacity/scale ramp on current/past change | 1000ms easeInOutSine |
| Auto-pan task change | crossfade between panels | 1200ms easeInOutSine |
| Horizontal auto-scroll | scroll to current task | 800ms easeInOutSine |
| Minutes-remaining text | crossfade once per minute | 500ms easeInOutSine |

Anything not in this table needs a deliberate decision against the rules
above before it ships.

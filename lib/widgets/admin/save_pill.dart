import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../config/motion_constants.dart';
import '../../config/theme_constants.dart';

enum SavePillState { hidden, unsaved, saving, saved, error }

/// The single save affordance for the admin panel: a floating pill that
/// replaces the old toolbar button + warning banner + snackbar trio.
///
/// hidden → (edits) → unsaved (amber) → saving → saved flash (teal) → hidden
///                                    ↘ error (ink, plain-English + Retry)
class SavePill extends StatelessWidget {
  final SavePillState state;
  final String? errorMessage;
  final VoidCallback onSave;

  const SavePill({
    super.key,
    required this.state,
    required this.onSave,
    this.errorMessage,
  });

  @override
  Widget build(BuildContext context) {
    final visible = state != SavePillState.hidden;

    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        duration: AdminMotion.sheet,
        curve: AdminMotion.ease,
        offset: visible ? Offset.zero : const Offset(0, 2),
        child: AnimatedOpacity(
          duration: AdminMotion.state,
          curve: AdminMotion.ease,
          opacity: visible ? 1 : 0,
          child: _buildPill(context),
        ),
      ),
    );
  }

  Widget _buildPill(BuildContext context) {
    final (Color bg, Color fg) = switch (state) {
      SavePillState.saved => (AppColors.brandPrimary, Colors.white),
      SavePillState.error => (AppColors.brandText, Colors.white),
      _ => (AppColors.brandAccent, const Color(0xFF4A3200)),
    };

    return Material(
      color: Colors.transparent,
      child: AnimatedContainer(
        duration: AdminMotion.state,
        curve: AdminMotion.ease,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          boxShadow: [
            BoxShadow(
              color: bg.withValues(alpha: 0.38),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: InkWell(
          onTap: state == SavePillState.unsaved ? onSave : null,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.x6, vertical: AppSpace.x3),
            child: AnimatedSize(
              duration: AdminMotion.state,
              curve: AdminMotion.ease,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: _content(fg),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(Color fg) {
    final textStyle = TextStyle(
      color: fg,
      fontWeight: FontWeight.w700,
      fontSize: 14,
    );

    switch (state) {
      case SavePillState.saving:
        return [
          SizedBox(
            width: 15,
            height: 15,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          ),
          const SizedBox(width: AppSpace.x2),
          Text('Saving…', style: textStyle),
        ];
      case SavePillState.saved:
        return [
          Icon(LucideIcons.check, size: 16, color: fg),
          const SizedBox(width: AppSpace.x2),
          Text('Saved', style: textStyle),
        ];
      case SavePillState.error:
        return [
          Icon(LucideIcons.alertCircle, size: 16, color: fg),
          const SizedBox(width: AppSpace.x2),
          Flexible(
            child: Text(
              errorMessage ?? "Couldn't save your changes.",
              style: textStyle.copyWith(fontWeight: FontWeight.w500),
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
          ),
          const SizedBox(width: AppSpace.x2),
          TextButton(
            onPressed: onSave,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.brandAccentLight,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.x2),
              minimumSize: const Size(0, 32),
            ),
            child: const Text('Retry'),
          ),
        ];
      // hidden renders its last visible content while animating out;
      // unsaved is the default call to action.
      case SavePillState.hidden:
      case SavePillState.unsaved:
        return [
          Icon(LucideIcons.save, size: 16, color: fg),
          const SizedBox(width: AppSpace.x2),
          Text('Save changes', style: textStyle),
        ];
    }
  }
}

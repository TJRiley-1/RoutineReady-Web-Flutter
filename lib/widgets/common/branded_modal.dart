import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../config/theme_constants.dart';

/// Shared chrome for the admin dialogs: an ink-teal gradient header with an
/// icon chip, serif title and close button — matching the admin header band —
/// over a white content area. Pass [footer] for a pinned bar under the
/// scrolling content, [leading]/[headerActions] for extra header controls.
class BrandedModal extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final double maxWidth;
  final double maxHeight;
  final Widget child;
  final Widget? footer;
  final Widget? leading;
  final List<Widget> headerActions;
  final EdgeInsetsGeometry contentPadding;

  const BrandedModal({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.subtitle,
    this.maxWidth = 560,
    this.maxHeight = 640,
    this.footer,
    this.leading,
    this.headerActions = const [],
    this.contentPadding = const EdgeInsets.all(AppSpace.x6),
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.sheet),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.brandInk2, AppColors.brandPrimaryDark],
                ),
              ),
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.x4, vertical: AppSpace.x3),
              child: Row(
                children: [
                  if (leading != null) ...[
                    leading!,
                    const SizedBox(width: AppSpace.x2),
                  ],
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 18, color: Colors.white),
                  ),
                  const SizedBox(width: AppSpace.x3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontFamily: kSerifFont,
                            fontSize: 19,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: 0.65),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  ...headerActions,
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(LucideIcons.x,
                        size: 20, color: Colors.white),
                    tooltip: 'Close',
                  ),
                ],
              ),
            ),
            Flexible(
              fit: FlexFit.tight,
              child: Padding(padding: contentPadding, child: child),
            ),
            if (footer != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.x6, vertical: AppSpace.x3),
                decoration: const BoxDecoration(
                  color: AppColors.brandBgSubtle,
                  border: Border(
                    top: BorderSide(color: AppColors.brandBorder),
                  ),
                ),
                child: footer,
              ),
          ],
        ),
      ),
    );
  }
}

/// Small-caps section label used inside branded modals ("Account",
/// "Display Mode", …) — replaces ad-hoc bold Texts.
class ModalSectionLabel extends StatelessWidget {
  final String text;

  const ModalSectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.x2),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
          color: AppColors.brandPrimaryDark,
        ),
      ),
    );
  }
}

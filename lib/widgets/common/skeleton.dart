import 'package:flutter/material.dart';
import '../../config/motion_constants.dart';
import '../../config/theme_constants.dart';

/// A softly pulsing placeholder block, used while real content loads.
/// Calmer than a spinner: the page keeps its shape, nothing rotates.
class SkeletonBox extends StatefulWidget {
  final double? width;
  final double height;
  final double radius;

  const SkeletonBox({
    super.key,
    this.width,
    this.height = 16,
    this.radius = AppRadius.control,
  });

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AdminMotion.skeletonLoop,
  )..repeat(reverse: true);

  late final Animation<double> _opacity =
      Tween<double>(begin: 1.0, end: 0.45).animate(
    CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: const Color(0xFFE6EBE9),
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

/// Loading layout for the admin panel: a toolbar strip and a content card
/// sketched in skeleton blocks, so the page arrives already composed.
class AdminSkeleton extends StatelessWidget {
  const AdminSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.x4, vertical: AppSpace.x3),
          child: const SafeArea(
            bottom: false,
            child: Row(
              children: [
                SkeletonBox(width: 180, height: 22),
                Spacer(),
                SkeletonBox(width: 120, height: 36),
                SizedBox(width: AppSpace.x2),
                SkeletonBox(width: 120, height: 36),
              ],
            ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.x4),
            child: Container(
              padding: const EdgeInsets.all(AppSpace.x4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: AppColors.brandBorder),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 140, height: 20),
                  SizedBox(height: AppSpace.x4),
                  Row(
                    children: [
                      Expanded(child: SkeletonBox(height: 120)),
                      SizedBox(width: AppSpace.x3),
                      Expanded(child: SkeletonBox(height: 120)),
                      SizedBox(width: AppSpace.x3),
                      Expanded(child: SkeletonBox(height: 120)),
                    ],
                  ),
                  SizedBox(height: AppSpace.x4),
                  SkeletonBox(height: 14, width: 220),
                  SizedBox(height: AppSpace.x3),
                  Expanded(child: SkeletonBox(height: double.infinity)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

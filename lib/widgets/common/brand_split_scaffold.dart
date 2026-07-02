import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../config/theme_constants.dart';
import 'brand_logo.dart';

/// Shared chrome for the pre-app screens (login, mode select, setup):
/// a deep ink-teal brand panel beside the content on wide screens, a slim
/// brand strip above it on phones. Matches the website's hero treatment.
class BrandSplitScaffold extends StatelessWidget {
  final Widget child;
  final double maxChildWidth;

  const BrandSplitScaffold({
    super.key,
    required this.child,
    this.maxChildWidth = 440,
  });

  static const _inkGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.brandInk, AppColors.brandInk2, Color(0xFF123C37)],
  );

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 900;

    final content = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.x8),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxChildWidth),
          child: child,
        ),
      ),
    );

    if (!wide) {
      return Scaffold(
        body: Column(
          children: [
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(gradient: _inkGradient),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.x4, vertical: AppSpace.x3),
                  child: const BrandLockup(
                    markSize: 34,
                    fontSize: 20,
                    direction: Axis.horizontal,
                    onDark: true,
                  ),
                ),
              ),
            ),
            Expanded(child: content),
          ],
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          Expanded(flex: 5, child: _BrandPanel()),
          Expanded(flex: 6, child: content),
        ],
      ),
    );
  }
}

class _BrandPanel extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: BrandSplitScaffold._inkGradient,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.x12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const BrandLogo(size: 56, onDark: true),
            const SizedBox(height: AppSpace.x6),
            const Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: 'Routine\n',
                    style: TextStyle(color: Colors.white)),
                TextSpan(
                    text: 'Ready',
                    style: TextStyle(color: AppColors.brandPrimaryMid)),
              ]),
              style: TextStyle(
                fontFamily: kSerifFont,
                fontSize: 52,
                height: 1.05,
                fontWeight: FontWeight.w600,
                letterSpacing: -1,
              ),
            ),
            const SizedBox(height: AppSpace.x4),
            Text(
              'Visual schedules for calmer classrooms.',
              style: TextStyle(
                fontSize: 17,
                color: Colors.white.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: AppSpace.x8),
            const _BrandPoint(
              icon: LucideIcons.clock,
              text: 'Children always know what comes next',
            ),
            const _BrandPoint(
              icon: LucideIcons.monitor,
              text: 'Runs on any classroom display',
            ),
            const _BrandPoint(
              icon: LucideIcons.smartphone,
              text: 'Managed from your phone, between lessons',
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandPoint extends StatelessWidget {
  final IconData icon;
  final String text;

  const _BrandPoint({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.x3),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.15),
              ),
            ),
            child: Icon(icon, size: 17, color: AppColors.brandPrimaryMid),
          ),
          const SizedBox(width: AppSpace.x3),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 14,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

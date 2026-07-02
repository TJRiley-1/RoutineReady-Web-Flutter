import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../config/theme_constants.dart';
import '../../providers/auth_provider.dart';
import '../../providers/membership_provider.dart';
import '../../providers/school_provider.dart';
import '../../providers/session_provider.dart';
import '../../widgets/common/brand_split_scaffold.dart';

class ModeSelectScreen extends ConsumerStatefulWidget {
  const ModeSelectScreen({super.key});

  @override
  ConsumerState<ModeSelectScreen> createState() => _ModeSelectScreenState();
}

class _ModeSelectScreenState extends ConsumerState<ModeSelectScreen> {
  void _selectMode(String mode) {
    ref.read(sessionModeProvider.notifier).state = mode;
  }

  @override
  Widget build(BuildContext context) {
    final schoolState = ref.watch(schoolProvider);

    return BrandSplitScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Choose how to use this device',
            style: TextStyle(
              fontFamily: kSerifFont,
              fontSize: 28,
              fontWeight: FontWeight.w600,
              color: AppColors.brandText,
            ),
          ),
          const SizedBox(height: AppSpace.x2),
          schoolState.whenOrNull(
                data: (state) => state != null
                    ? Text(
                        '${state.school.schoolName} · ${state.school.className}',
                        style: const TextStyle(
                          fontSize: 15,
                          color: AppColors.brandTextMuted,
                        ),
                      )
                    : const SizedBox.shrink(),
              ) ??
              const SizedBox.shrink(),
          const SizedBox(height: AppSpace.x8),
          _ModeTile(
            icon: LucideIcons.monitor,
            title: 'Display Mode',
            description:
                'Full-screen schedule for the classroom screen. Children watch — nothing to touch.',
            color: AppColors.brandPrimary,
            onTap: () => _selectMode('display'),
          ),
          const SizedBox(height: AppSpace.x3),
          _ModeTile(
            icon: LucideIcons.slidersHorizontal,
            title: 'Admin Mode',
            description:
                'Edit tasks, templates, themes, and display settings.',
            color: AppColors.brandAccentDeep,
            onTap: () => _selectMode('admin'),
          ),
          const SizedBox(height: AppSpace.x6),
          Row(
            children: [
              // Show "Change Classroom" if user has org membership
              if (ref.watch(membershipProvider).valueOrNull != null) ...[
                TextButton.icon(
                  onPressed: () {
                    ref.read(selectedClassroomProvider.notifier).state = null;
                  },
                  icon: const Icon(LucideIcons.arrowLeft, size: 16),
                  label: const Text('Change Classroom'),
                ),
                const SizedBox(width: AppSpace.x4),
              ],
              TextButton.icon(
                onPressed: () {
                  ref.read(authActionsProvider).signOut();
                },
                icon: const Icon(LucideIcons.logOut, size: 16),
                label: const Text('Sign Out'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A full-width mode tile: colour medallion, title + description, chevron.
class _ModeTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final Color color;
  final VoidCallback onTap;

  const _ModeTile({
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(AppRadius.sheet),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sheet),
        child: Container(
          padding: const EdgeInsets.all(AppSpace.x4),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.brandBorder, width: 1.5),
            borderRadius: BorderRadius.circular(AppRadius.sheet),
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, size: 26, color: color),
              ),
              const SizedBox(width: AppSpace.x4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.brandText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.brandTextMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpace.x2),
              const Icon(LucideIcons.chevronRight,
                  size: 20, color: AppColors.brandTextMuted),
            ],
          ),
        ),
      ),
    );
  }
}

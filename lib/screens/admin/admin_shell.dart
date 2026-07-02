import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../config/theme_constants.dart';
import '../../models/task.dart';
import '../../models/template.dart';
import '../../providers/school_provider.dart';
import '../../providers/session_provider.dart';
import '../../utils/theme_utils.dart';
import '../../utils/time_utils.dart';
import '../../widgets/admin/onboarding_tour.dart';
import '../../widgets/admin/save_pill.dart';
import '../../widgets/common/skeleton.dart';
import '../paywall/paywall_screen.dart';
import 'timeline_editor.dart';
import 'template_manager.dart';
import 'display_settings_modal.dart';
import 'theme_chooser_modal.dart';
import 'theme_editor_modal.dart';
import 'user_settings_modal.dart';

class AdminShell extends ConsumerStatefulWidget {
  const AdminShell({super.key});

  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell> {
  Timer? _timer;
  int _currentTaskIndex = -1;
  double _elapsedInTask = 0;
  bool _showTour = false;
  final ScrollController _scrollController = ScrollController();

  // Save pill state: a short "Saved" flash after success, and a
  // plain-English error with Retry on failure.
  bool _showSavedFlash = false;
  String? _saveError;
  Timer? _savedFlashTimer;

  // GlobalKeys for tour spotlight targets
  final _keyTaskEditor = GlobalKey();
  final _keyAddTask = GlobalKey();
  final _keyDisplaySettings = GlobalKey();
  final _keyChangeTheme = GlobalKey();
  final _keySaveButton = GlobalKey();
  final _keyExitAdmin = GlobalKey();
  final _keyOverflowMenu = GlobalKey();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _updateProgress());
    _updateProgress();
    _checkOnboarding();
  }

  Future<void> _checkOnboarding() async {
    final seen = await hasSeenOnboarding();
    if (!seen && mounted) {
      // Delay to let the UI render so GlobalKeys have valid contexts
      await Future.delayed(const Duration(milliseconds: 600));
      if (mounted) setState(() => _showTour = true);
    }
  }

  void startTour() {
    setState(() => _showTour = true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _savedFlashTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _updateProgress() {
    final schoolState = ref.read(schoolProvider).valueOrNull;
    if (schoolState == null) return;

    final progress = getCurrentTaskProgress(
      DateTime.now(),
      schoolState.timeline.startTime,
      schoolState.timeline.tasks,
    );

    if (mounted &&
        (_currentTaskIndex != progress.currentTaskIndex ||
            _elapsedInTask != progress.elapsedInTask)) {
      setState(() {
        _currentTaskIndex = progress.currentTaskIndex;
        _elapsedInTask = progress.elapsedInTask;
      });
    }
  }

  void _exitAdmin() {
    ref.read(sessionModeProvider.notifier).state = null;
  }

  Future<void> _saveAll() async {
    setState(() => _saveError = null);
    try {
      await ref.read(schoolProvider.notifier).saveAll();
      if (mounted) {
        setState(() => _showSavedFlash = true);
        _savedFlashTimer?.cancel();
        _savedFlashTimer = Timer(const Duration(milliseconds: 1600), () {
          if (mounted) setState(() => _showSavedFlash = false);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _saveError =
            "Couldn't save — check your connection.");
      }
    }
  }

  SavePillState _savePillState(SchoolState state) {
    if (state.isSaving) return SavePillState.saving;
    if (_saveError != null && state.hasUnsavedChanges) return SavePillState.error;
    if (state.hasUnsavedChanges) return SavePillState.unsaved;
    if (_showSavedFlash) return SavePillState.saved;
    // Keep the pill on screen (in its resting state) while the tour runs so
    // the "Save Your Work" step has something to spotlight.
    if (_showTour) return SavePillState.saved;
    return SavePillState.hidden;
  }

  void _showSaveAsTemplate() {
    final schoolState = ref.read(schoolProvider).valueOrNull;
    if (schoolState == null) return;

    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save as Template'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Template Name',
            hintText: 'e.g. Morning Routine',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                final newTemplate = TaskTemplate(
                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                  name: controller.text.trim(),
                  startTime: schoolState.timeline.startTime,
                  endTime: schoolState.timeline.endTime,
                  tasks: schoolState.timeline.tasks
                      .map((t) => Task.fromJson(t.toJson()))
                      .toList(),
                  // Capture the current look so it follows this template.
                  settings: schoolState.displaySettings,
                  theme: schoolState.currentTheme,
                  endCard: schoolState.timeline.endCard,
                );
                ref.read(schoolProvider.notifier).updateTemplates(
                    [...schoolState.templates, newTemplate]);
                Navigator.pop(ctx);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showDisplaySettings() {
    showDialog(
      context: context,
      builder: (_) => const DisplaySettingsModal(),
    );
  }

  void _showThemeChooser() {
    showDialog(
      context: context,
      builder: (_) => ThemeChooserModal(
        onCreateCustom: () {
          Navigator.pop(context);
          _showThemeEditor(null);
        },
        onEditCustom: (theme) {
          Navigator.pop(context);
          _showThemeEditor(theme);
        },
      ),
    );
  }

  void _showThemeEditor(dynamic editingTheme) {
    showDialog(
      context: context,
      builder: (_) => ThemeEditorModal(
        editingTheme: editingTheme,
        onBack: () {
          Navigator.pop(context);
          _showThemeChooser();
        },
      ),
    );
  }

  void _showUserSettings() {
    showDialog(
      context: context,
      builder: (_) => UserSettingsModal(onStartTour: startTour),
    );
  }

  @override
  Widget build(BuildContext context) {
    final schoolState = ref.watch(schoolProvider);
    final isNarrow =
        MediaQuery.of(context).size.width < kAdminNarrowBreakpoint;

    return schoolState.when(
      loading: () => const Scaffold(body: AdminSkeleton()),
      error: (e, _) => Scaffold(body: _ErrorState(detail: '$e')),
      data: (state) {
        if (state == null) {
          return const Scaffold(body: AdminSkeleton());
        }

        final theme = getActiveTheme(state.currentTheme, state.customThemes);
        final canSave = !state.isFreeMode && !state.isSessionOnlyMode;

        return Scaffold(
          body: Stack(
            children: [
              Column(
                children: [
                  isNarrow
                      ? _buildNarrowToolbar(state)
                      : _buildWideToolbar(state),

                  // Free tier banner
                  if (state.isFreeMode)
                    Container(
                      key: _keySaveButton, // Tour step 5 target (free variant)
                      color: AppColors.brandPrimaryBg,
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.x4, vertical: 10),
                      child: Row(
                        children: [
                          const Icon(LucideIcons.sparkles,
                              color: AppColors.brandPrimary, size: 18),
                          const SizedBox(width: AppSpace.x2),
                          const Expanded(
                            child: Text(
                              'Free plan — 5 tasks, preset themes only, no saving. Upgrade for full features!',
                              style: TextStyle(
                                color: AppColors.brandPrimary,
                                fontWeight: FontWeight.w500,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          OutlinedButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const PaywallScreen(),
                                ),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.brandPrimary,
                              side: const BorderSide(
                                  color: AppColors.brandPrimary),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpace.x4),
                            ),
                            child: const Text('Upgrade'),
                          ),
                        ],
                      ),
                    ),

                  // Session-only mode banner (staff)
                  if (state.isSessionOnlyMode)
                    Container(
                      color: AppColors.brandPrimaryBg,
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.x4, vertical: 10),
                      child: const Row(
                        children: [
                          Icon(LucideIcons.info,
                              color: AppColors.brandPrimaryDark, size: 18),
                          SizedBox(width: AppSpace.x2),
                          Expanded(
                            child: Text(
                              'Session-only mode — changes are temporary and will not be saved.',
                              style: TextStyle(
                                color: AppColors.brandPrimaryDark,
                                fontWeight: FontWeight.w500,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Main content
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      physics: const ClampingScrollPhysics(),
                      // Extra bottom padding keeps content clear of the pill
                      padding: const EdgeInsets.fromLTRB(
                          AppSpace.x4, AppSpace.x4, AppSpace.x4, 96),
                      child: Column(
                        children: [
                          // Weekly Schedule (paid + teacher only)
                          if (canSave) ...[
                            TemplateManager(
                              templates: state.templates,
                              weeklySchedule: state.weeklySchedule,
                            ),
                            const SizedBox(height: AppSpace.x4),
                          ],
                          // Task Editor
                          TimelineEditor(
                            timeline: state.timeline,
                            displaySettings: state.displaySettings,
                            theme: theme,
                            currentTaskIndex: _currentTaskIndex,
                            elapsedInTask: _elapsedInTask,
                            tourKeyEditor: _keyTaskEditor,
                            tourKeyAddTask: _keyAddTask,
                            onSaveAsTemplate:
                                canSave ? _showSaveAsTemplate : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // Floating save pill — the single save affordance
              if (canSave)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: AppSpace.x6,
                  child: Center(
                    child: Container(
                      key: _keySaveButton,
                      child: SavePill(
                        state: _savePillState(state),
                        errorMessage: _saveError,
                        onSave: _saveAll,
                      ),
                    ),
                  ),
                ),

              // Onboarding tour overlay
              if (_showTour)
                OnboardingTourOverlay(
                  steps: _buildTourSteps(state.isFreeMode, isNarrow),
                  onComplete: () => setState(() => _showTour = false),
                ),
            ],
          ),
        );
      },
    );
  }

  /// Chip style for actions living on the ink-teal header band.
  static ButtonStyle get _bandChipStyle => ElevatedButton.styleFrom(
        backgroundColor: Colors.white.withValues(alpha: 0.13),
        foregroundColor: Colors.white,
        elevation: 0,
        shadowColor: Colors.transparent,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.x4, vertical: AppSpace.x3),
      );

  static const _bandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.brandInk2, AppColors.brandPrimaryDark],
  );

  /// Wide (≥760px) header band: classroom name in the brand serif on deep
  /// teal, actions as translucent chips that wrap instead of overflowing.
  Widget _buildWideToolbar(SchoolState state) {
    return Container(
      decoration: const BoxDecoration(gradient: _bandGradient),
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.x6, vertical: AppSpace.x4),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.school.className,
                    style: const TextStyle(
                      fontFamily: kSerifFont,
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${state.school.schoolName} · Timeline editor',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.65),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Wrap(
              spacing: AppSpace.x2,
              runSpacing: AppSpace.x2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ElevatedButton.icon(
                  key: _keyDisplaySettings,
                  onPressed: _showDisplaySettings,
                  style: _bandChipStyle,
                  icon: const Icon(LucideIcons.monitor, size: 17),
                  label: const Text('Display Settings'),
                ),
                ElevatedButton.icon(
                  key: _keyChangeTheme,
                  onPressed: _showThemeChooser,
                  style: _bandChipStyle,
                  icon: const Icon(LucideIcons.palette, size: 17),
                  label: const Text('Change Theme'),
                ),
                ElevatedButton.icon(
                  onPressed: _showUserSettings,
                  style: _bandChipStyle,
                  icon: const Icon(LucideIcons.settings, size: 17),
                  label: const Text('User Settings'),
                ),
                ElevatedButton.icon(
                  key: _keyExitAdmin,
                  onPressed: _exitAdmin,
                  style: _bandChipStyle,
                  icon: const Icon(LucideIcons.arrowLeft, size: 17),
                  label: const Text('Exit Admin'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Narrow (<760px) header band: title plus a single overflow menu with
  /// thumb-sized entries — the old six-button row collided on phones.
  Widget _buildNarrowToolbar(SchoolState state) {
    return Container(
      decoration: const BoxDecoration(gradient: _bandGradient),
      padding: const EdgeInsets.only(left: AppSpace.x4, right: AppSpace.x1),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      state.school.className,
                      style: const TextStyle(
                        fontFamily: kSerifFont,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${state.school.schoolName} · Timeline editor',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.white.withValues(alpha: 0.65),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                key: _keyOverflowMenu,
                icon: const Icon(LucideIcons.moreVertical,
                    color: Colors.white),
                tooltip: 'Menu',
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.card),
                ),
                onSelected: (value) {
                  switch (value) {
                    case 'display':
                      _showDisplaySettings();
                    case 'theme':
                      _showThemeChooser();
                    case 'settings':
                      _showUserSettings();
                    case 'exit':
                      _exitAdmin();
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: 'display',
                    height: 48,
                    child: Row(children: [
                      Icon(LucideIcons.monitor,
                          size: 18, color: AppColors.brandTextMuted),
                      SizedBox(width: AppSpace.x3),
                      Text('Display Settings'),
                    ]),
                  ),
                  PopupMenuItem(
                    value: 'theme',
                    height: 48,
                    child: Row(children: [
                      Icon(LucideIcons.palette,
                          size: 18, color: AppColors.brandTextMuted),
                      SizedBox(width: AppSpace.x3),
                      Text('Change Theme'),
                    ]),
                  ),
                  PopupMenuItem(
                    value: 'settings',
                    height: 48,
                    child: Row(children: [
                      Icon(LucideIcons.settings,
                          size: 18, color: AppColors.brandTextMuted),
                      SizedBox(width: AppSpace.x3),
                      Text('User Settings'),
                    ]),
                  ),
                  PopupMenuItem(
                    value: 'exit',
                    height: 48,
                    child: Row(children: [
                      Icon(LucideIcons.arrowLeft,
                          size: 18, color: AppColors.brandTextMuted),
                      SizedBox(width: AppSpace.x3),
                      Text('Exit Admin'),
                    ]),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<TourStep> _buildTourSteps(bool isFreeMode, bool isNarrow) {
    // On phones the Display Settings / Change Theme buttons live inside the
    // overflow menu, so both of those steps spotlight the menu button.
    final displayKey = isNarrow ? _keyOverflowMenu : _keyDisplaySettings;
    final themeKey = isNarrow ? _keyOverflowMenu : _keyChangeTheme;
    final exitKey = isNarrow ? _keyOverflowMenu : _keyExitAdmin;

    return [
      TourStep(
        targetKey: _keyTaskEditor,
        title: 'Your Timeline',
        description:
            'This is your daily schedule. Set the start time so the display '
            'knows when your first task begins, then add tasks with names, '
            'icons, and durations.',
      ),
      TourStep(
        targetKey: _keyAddTask,
        title: 'Add Tasks',
        description:
            'Add a new task to your timeline. Each task has a name, an optional '
            'icon, and a duration. Tap an existing task card to edit its details.',
      ),
      TourStep(
        targetKey: displayKey,
        title: 'Display Settings',
        description:
            'Configure how your timeline appears on screen. Choose between '
            'horizontal, multi-row, or auto-pan layouts. Set up banners, '
            'clock display, and screen resolution.'
            '${isNarrow ? ' You\'ll find it in this menu.' : ''}',
      ),
      TourStep(
        targetKey: themeKey,
        title: 'Visual Themes',
        description:
            'Select a visual theme for your classroom display. '
            '${isFreeMode ? 'Preset themes are included with the free plan. Upgrade to create custom themes.' : 'Choose a preset theme or create your own with custom colours, fonts, and styles.'}',
      ),
      TourStep(
        targetKey: _keySaveButton,
        title: isFreeMode ? 'Free Plan' : 'Save Your Work',
        description: isFreeMode
            ? 'You are on the free plan. Changes are stored in your browser '
              'for this session. Upgrade to save your schedules, sync across '
              'devices, and access all features.'
            : 'When you make changes, this button appears — tap it to sync '
              'them to all connected displays. Any device logged into your '
              'classroom will update automatically.',
      ),
      TourStep(
        targetKey: exitKey,
        title: 'View Your Display',
        description:
            'When your schedule is ready, exit the admin panel to see the '
            'classroom display. Open this same link on your classroom screen '
            'and select Display Mode to show the timeline.',
      ),
    ];
  }
}

/// Friendly full-screen error with a retry — replaces the raw `Error: $e`.
class _ErrorState extends ConsumerWidget {
  final String detail;

  const _ErrorState({required this.detail});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.x8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpace.x4),
                decoration: const BoxDecoration(
                  color: AppColors.brandPrimaryBg,
                  shape: BoxShape.circle,
                ),
                child: const Icon(LucideIcons.cloudOff,
                    size: 40, color: AppColors.brandPrimary),
              ),
              const SizedBox(height: AppSpace.x6),
              const Text(
                "We couldn't load your classroom",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.brandText,
                ),
              ),
              const SizedBox(height: AppSpace.x2),
              const Text(
                'Check your internet connection and try again. '
                'Your saved schedule is safe.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.brandTextMuted),
              ),
              const SizedBox(height: AppSpace.x6),
              ElevatedButton.icon(
                onPressed: () => ref.invalidate(schoolProvider),
                icon: const Icon(LucideIcons.refreshCw, size: 18),
                label: const Text('Try again'),
              ),
              const SizedBox(height: AppSpace.x4),
              Text(
                detail,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 11, color: AppColors.brandTextMuted),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

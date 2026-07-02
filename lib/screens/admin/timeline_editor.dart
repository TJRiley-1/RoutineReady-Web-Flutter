import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../config/theme_constants.dart';
import '../../data/defaults.dart';
import '../../data/icon_library.dart';
import '../../models/active_timeline.dart';
import '../../models/display_settings.dart';
import '../../models/end_card.dart';
import '../../models/task.dart';
import '../../models/theme_config.dart';
import '../../providers/school_provider.dart';
import '../../utils/theme_utils.dart';
import '../../utils/time_utils.dart';
import '../../widgets/display/transition_indicator.dart';
import '../display/horizontal_display.dart';
import '../display/multi_row_display.dart';
import '../display/auto_pan_display.dart';
import 'task_editor_modal.dart';

class TimelineEditor extends ConsumerStatefulWidget {
  final ActiveTimeline timeline;
  final DisplaySettings displaySettings;
  final ThemeConfig theme;
  final int currentTaskIndex;
  final double elapsedInTask;
  final GlobalKey? tourKeyEditor;
  final GlobalKey? tourKeyAddTask;
  final VoidCallback? onSaveAsTemplate;

  const TimelineEditor({
    super.key,
    required this.timeline,
    required this.displaySettings,
    required this.theme,
    required this.currentTaskIndex,
    required this.elapsedInTask,
    this.tourKeyEditor,
    this.tourKeyAddTask,
    this.onSaveAsTemplate,
  });

  @override
  ConsumerState<TimelineEditor> createState() => _TimelineEditorState();
}

class _TimelineEditorState extends ConsumerState<TimelineEditor> {
  /// Quiet secondary action: white pill, hairline border, teal-dark text.
  static final ButtonStyle _quietPillStyle = OutlinedButton.styleFrom(
    shape: const StadiumBorder(),
    backgroundColor: Colors.white,
    foregroundColor: AppColors.brandPrimaryDark,
    side: const BorderSide(color: AppColors.brandBorder, width: 1.5),
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
  );

  /// Primary action: brand-teal filled pill (replaces the off-palette green).
  static final ButtonStyle _primaryPillStyle = ElevatedButton.styleFrom(
    shape: const StadiumBorder(),
    elevation: 0,
    shadowColor: Colors.transparent,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
  );

  final ScrollController _taskScrollController = ScrollController();

  /// Id of the task whose following transition is selected for width editing.
  dynamic _selectedTransitionId;

  // Card-size clamps and step. Width step (20) and height step (16) preserve the
  // default 200×160 (1.25) aspect ratio.
  static const int _minCardWidth = 120;
  static const int _maxCardWidth = 400;
  static const int _minCardHeight = 100;
  static const int _maxCardHeight = 320;
  static const int _cardWidthStep = 20;
  static const int _cardHeightStep = 16;

  @override
  void dispose() {
    _taskScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final displaySettings = widget.displaySettings;
    final isNarrow =
        MediaQuery.of(context).size.width < kAdminNarrowBreakpoint;
    final isEmpty = widget.timeline.tasks.isEmpty;

    return Card(
      key: widget.tourKeyEditor,
      child: Padding(
        padding: EdgeInsets.all(isNarrow ? AppSpace.x3 : AppSpace.x4),
        child: Column(
          children: [
            isNarrow ? _buildNarrowHeader() : _buildWideHeader(),
            const SizedBox(height: 16),
            if (isEmpty)
              _buildEmptyState()
            else if (isNarrow)
              _buildMobileList()
            else ...[
              _buildCardSizeControls(),
              const SizedBox(height: 12),
              _buildDesktopStrip(),
            ],
            if (!isEmpty) ...[
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 8),
              Text(
                'Live Display Preview - ${displaySettings.width}x${displaySettings.height} at ${displaySettings.scale}%',
                style: const TextStyle(
                  fontFamily: kSerifFont,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.brandText,
                ),
              ),
              const SizedBox(height: 8),
              if (!isNarrow && displaySettings.mode != 'auto-pan')
                _buildTransitionWidthControl(widget.timeline),
              _buildLivePreview(),
            ],
          ],
        ),
      ),
    );
  }

  /// Desktop header: centred title over left/right action groups.
  Widget _buildWideHeader() {
    final timeline = widget.timeline;
    return Builder(builder: (context) {
              final schoolState = ref.watch(schoolProvider).valueOrNull;
              final isFree = schoolState?.isFreeMode ?? false;
              final atLimit = isFree && timeline.tasks.length >= 5;
              // Which template is being edited (null = an unsaved, ad-hoc timeline).
              final activeId = schoolState?.activeTemplateId;
              final activeName = activeId != null
                  ? schoolState?.templates
                      .where((t) => t.id.toString() == activeId)
                      .firstOrNull
                      ?.name
                  : null;
              return Stack(
                alignment: Alignment.center,
                children: [
                  // Centred title + which template is being edited
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            'Edit Tasks',
                            style: TextStyle(
                              fontFamily: kSerifFont,
                              fontSize: 19,
                              fontWeight: FontWeight.w600,
                              color: AppColors.brandText,
                            ),
                          ),
                          if (isFree) ...[
                            const SizedBox(width: 8),
                            Text(
                              '${timeline.tasks.length}/5',
                              style: TextStyle(
                                fontSize: 14,
                                color: atLimit
                                    ? AppColors.brandError
                                    : AppColors.brandTextMuted,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            activeName != null
                                ? LucideIcons.fileText
                                : LucideIcons.fileQuestion,
                            size: 13,
                            color: AppColors.brandTextMuted,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              activeName != null
                                  ? 'Editing: $activeName'
                                  : 'Editing: unsaved timeline (not based on a template)',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: AppColors.brandTextMuted,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  // Right-aligned buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (widget.onSaveAsTemplate != null) ...[
                        OutlinedButton.icon(
                          onPressed: widget.onSaveAsTemplate,
                          style: _quietPillStyle,
                          icon:
                              const Icon(LucideIcons.bookmarkPlus, size: 16),
                          label: const Text('Save as Template'),
                        ),
                        const SizedBox(width: 8),
                      ],
                      OutlinedButton.icon(
                        onPressed: timeline.tasks.length < 2
                            ? null
                            : () => _openReorderDialog(context),
                        style: _quietPillStyle,
                        icon: const Icon(LucideIcons.arrowUpDown, size: 16),
                        label: const Text('Reorder'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        key: widget.tourKeyAddTask,
                        onPressed: atLimit ? null : () => _addTask(context),
                        style: _primaryPillStyle,
                        icon: const Icon(LucideIcons.plus, size: 16),
                        label: const Text('Add Task'),
                      ),
                    ],
                  ),
                ],
              );
            });
  }

  /// Card size controls — adjust width and height of every task card
  /// (and the End card) independently. Desktop only.
  Widget _buildCardSizeControls() {
    final timeline = widget.timeline;
    return Builder(builder: (context) {
              final hasTasks = timeline.tasks.isNotEmpty;
              final canWiden =
                  timeline.tasks.any((t) => t.width < _maxCardWidth);
              final canNarrow =
                  timeline.tasks.any((t) => t.width > _minCardWidth);
              final canTaller =
                  timeline.tasks.any((t) => t.height < _maxCardHeight);
              final canShorter =
                  timeline.tasks.any((t) => t.height > _minCardHeight);
              return Wrap(
                alignment: WrapAlignment.center,
                spacing: 24,
                runSpacing: 8,
                children: [
                  _SizeStepper(
                    label: 'Width',
                    onDecrease: hasTasks && canNarrow
                        ? () => _resizeAllCards(-_cardWidthStep, 0)
                        : null,
                    onIncrease: hasTasks && canWiden
                        ? () => _resizeAllCards(_cardWidthStep, 0)
                        : null,
                  ),
                  _SizeStepper(
                    label: 'Height',
                    onDecrease: hasTasks && canShorter
                        ? () => _resizeAllCards(0, -_cardHeightStep)
                        : null,
                    onIncrease: hasTasks && canTaller
                        ? () => _resizeAllCards(0, _cardHeightStep)
                        : null,
                  ),
                ],
              );
            });
  }

  /// Desktop editing strip: horizontal task cards with transitions.
  Widget _buildDesktopStrip() {
    final timeline = widget.timeline;
    final displaySettings = widget.displaySettings;
    final theme = widget.theme;
    final currentTaskIndex = widget.currentTaskIndex;
    final elapsedInTask = widget.elapsedInTask;
    return SizedBox(
      height: 266,
              child: Scrollbar(
                controller: _taskScrollController,
                thumbVisibility: true,
                child: SingleChildScrollView(
                  controller: _taskScrollController,
                  scrollDirection: Axis.horizontal,
                  // Top-align with a small pad so the empty space sits below the
                  // cards, not split evenly above and below.
                  child: Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Start time
                      _StartTimeCard(
                        startTime: timeline.startTime,
                        onChanged: (time) => _updateStartTime(time),
                      ),
                      const SizedBox(width: 16),
                      // Tasks
                      ...List.generate(timeline.tasks.length, (index) {
                        final task = timeline.tasks[index];
                        return Row(
                          children: [
                            _TaskEditCard(
                              task: task,
                              displaySettings: displaySettings,
                              onEdit: () => _editTask(context, task),
                              onDelete: () => _deleteTask(task.id),
                              onTimeAdjust: (delta) =>
                                  _adjustTime(task.id, delta),
                            ),
                            const SizedBox(width: 8),
                            if (displaySettings.mode != 'auto-pan')
                              GestureDetector(
                                onTap: () => setState(
                                    () => _selectedTransitionId = task.id),
                                child: Container(
                                  width: 120,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 4, vertical: 4),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: _selectedTransitionId == task.id
                                          ? AppColors.brandPrimary
                                          : Colors.transparent,
                                      width: 2,
                                    ),
                                    color: _selectedTransitionId == task.id
                                        ? AppColors.brandPrimaryBg
                                        : Colors.transparent,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        task.transitionScale != 1.0
                                            ? 'Transition ${task.transitionScale.toStringAsFixed(1)}×'
                                            : 'Transition',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: AppColors.brandTextMuted,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      TransitionIndicator(
                                        displaySettings: displaySettings,
                                        theme: theme,
                                        taskDuration: task.duration,
                                        elapsed: elapsedInTask,
                                        isPast: index < currentTaskIndex,
                                        isActive: index == currentTaskIndex,
                                        width: 100,
                                      ),
                                      // Manual row break (multi-row only) — not
                                      // shown after the last task.
                                      if (displaySettings.mode == 'multi-row' &&
                                          index <
                                              timeline.tasks.length - 1) ...[
                                        const SizedBox(height: 6),
                                        _RowBreakToggle(
                                          active: task.breakAfter,
                                          onTap: () =>
                                              _toggleBreakAfter(task.id),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            const SizedBox(width: 8),
                          ],
                        );
                      }),
                      // End ("Home Time") card — editable, can be hidden
                      _EndCardCell(
                        endCard: timeline.endCard ?? EndCard.initial(),
                        onEdit: () => _editEndCard(context),
                        onToggle: _toggleEndCard,
                      ),
                      const SizedBox(width: 16),
                      // End time
                      _EndTimeCard(
                        endTime:
                            calculateEndTime(timeline.startTime, timeline.tasks),
                      ),
                    ],
                  ),
                  ),
                ),
              ),
    );
  }

  /// Live preview panel — shared by the phone and desktop layouts.
  Widget _buildLivePreview() {
    final displaySettings = widget.displaySettings;
    final theme = widget.theme;
    return LayoutBuilder(
              builder: (context, constraints) {
                final aspectRatio = displaySettings.width / displaySettings.height;
                final previewWidth = constraints.maxWidth;
                final previewHeight = previewWidth / aspectRatio;
                return ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: previewWidth,
                    height: previewHeight,
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.brandBorder, width: 2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: FittedBox(
                      fit: BoxFit.contain,
                      alignment: Alignment.center,
                      child: SizedBox(
                        width: displaySettings.width.toDouble(),
                        height: displaySettings.height.toDouble(),
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: getBackgroundGradient(theme),
                          ),
                          child: _buildDisplayMode(),
                        ),
                      ),
                    ),
                  ),
                );
              },
    );
  }

  /// Phone layout: full-width task rows with drag-to-reorder, inline
  /// duration steppers, computed clock times, and swipe-to-delete.
  Widget _buildMobileList() {
    final timeline = widget.timeline;
    final endCard = timeline.endCard ?? EndCard.initial();

    return Column(
      children: [
        _MobileTimeRow(
          label: 'Start',
          time: timeline.startTime,
          accent: AppColors.brandPrimary,
          background: AppColors.brandPrimaryBg,
          onTap: _pickStartTime,
        ),
        const SizedBox(height: AppSpace.x2),
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: timeline.tasks.length,
          onReorder: _onMobileReorder,
          proxyDecorator: (child, index, animation) => Material(
            color: Colors.transparent,
            elevation: 6,
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: child,
          ),
          itemBuilder: (context, index) {
            final task = timeline.tasks[index];
            return Padding(
              key: ValueKey('task-${task.id}'),
              padding: const EdgeInsets.only(bottom: AppSpace.x2),
              child: _MobileTaskRow(
                task: task,
                index: index,
                timeRange:
                    '${_timeAtIndex(index)} – ${_timeAtIndex(index + 1)} · ${task.duration} min',
                isCurrent: index == widget.currentTaskIndex,
                onTap: () => _editTask(context, task),
                onDelete: () => _deleteTask(task.id),
                onTimeAdjust: (delta) => _adjustTime(task.id, delta),
              ),
            );
          },
        ),
        _MobileEndCardRow(
          endCard: endCard,
          onEdit: () => _editEndCard(context),
          onToggle: _toggleEndCard,
        ),
        const SizedBox(height: AppSpace.x2),
        _MobileTimeRow(
          label: 'End',
          time: calculateEndTime(timeline.startTime, timeline.tasks),
          accent: AppColors.brandAccentDeep,
          background: const Color(0xFFFDF4E3),
          onTap: null,
        ),
      ],
    );
  }

  /// Warm empty state for a brand-new classroom: no spinner, no bare card —
  /// a clear next step and an optional seeded example day.
  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(
          vertical: AppSpace.x8, horizontal: AppSpace.x4),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpace.x4),
            decoration: const BoxDecoration(
              color: AppColors.brandPrimaryBg,
              shape: BoxShape.circle,
            ),
            child: const Icon(LucideIcons.calendarPlus,
                size: 40, color: AppColors.brandPrimary),
          ),
          const SizedBox(height: AppSpace.x4),
          const Text(
            'Plan your first day',
            style: TextStyle(
              fontFamily: kSerifFont,
              fontSize: 21,
              fontWeight: FontWeight.w600,
              color: AppColors.brandText,
            ),
          ),
          const SizedBox(height: AppSpace.x2),
          const Text(
            'Add the tasks your class will see — each one shows its name, '
            'an icon, and how long it lasts.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.brandTextMuted),
          ),
          const SizedBox(height: AppSpace.x6),
          Wrap(
            spacing: AppSpace.x3,
            runSpacing: AppSpace.x2,
            alignment: WrapAlignment.center,
            children: [
              ElevatedButton.icon(
                onPressed: () => _addTask(context),
                icon: const Icon(LucideIcons.plus, size: 18),
                label: const Text('Add your first task'),
              ),
              OutlinedButton.icon(
                onPressed: _seedExampleDay,
                icon: const Icon(LucideIcons.sparkles, size: 18),
                label: const Text('Start from an example day'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Clock time at the start of task [index] (index == length gives the end).
  String _timeAtIndex(int index) {
    final parts = widget.timeline.startTime.split(':');
    var total = ((int.tryParse(parts[0]) ?? 0) * 60) +
        (parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0);
    final tasks = widget.timeline.tasks;
    for (var i = 0; i < index && i < tasks.length; i++) {
      total += tasks[i].duration;
    }
    final h = (total ~/ 60) % 24;
    final m = total % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  void _seedExampleDay() {
    final seeded =
        trialTasks.map((t) => Task.fromJson(t.toJson())).toList();
    ref
        .read(schoolProvider.notifier)
        .updateTimeline(widget.timeline.copyWith(tasks: seeded));
  }

  void _onMobileReorder(int oldIndex, int newIndex) {
    final tasks = List<Task>.from(widget.timeline.tasks);
    if (newIndex > oldIndex) newIndex -= 1;
    final task = tasks.removeAt(oldIndex);
    tasks.insert(newIndex, task);
    ref
        .read(schoolProvider.notifier)
        .updateTimeline(widget.timeline.copyWith(tasks: tasks));
  }

  Future<void> _pickStartTime() async {
    final parts =
        widget.timeline.startTime.split(':').map(int.parse).toList();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: parts[0], minute: parts[1]),
    );
    if (picked != null) {
      _updateStartTime(
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}',
      );
    }
  }

  /// Compact header for phones: title + add button, template line below.
  Widget _buildNarrowHeader() {
    final timeline = widget.timeline;
    final schoolState = ref.watch(schoolProvider).valueOrNull;
    final isFree = schoolState?.isFreeMode ?? false;
    final atLimit = isFree && timeline.tasks.length >= 5;
    final activeId = schoolState?.activeTemplateId;
    final activeName = activeId != null
        ? schoolState?.templates
            .where((t) => t.id.toString() == activeId)
            .firstOrNull
            ?.name
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'Edit Tasks',
              style: TextStyle(
                fontFamily: kSerifFont,
                fontSize: 19,
                fontWeight: FontWeight.w600,
                color: AppColors.brandText,
              ),
            ),
            if (isFree) ...[
              const SizedBox(width: AppSpace.x2),
              Text(
                '${timeline.tasks.length}/5',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: atLimit
                      ? AppColors.brandError
                      : AppColors.brandTextMuted,
                ),
              ),
            ],
            const Spacer(),
            ElevatedButton.icon(
              key: widget.tourKeyAddTask,
              onPressed: atLimit ? null : () => _addTask(context),
              style: _primaryPillStyle,
              icon: const Icon(LucideIcons.plus, size: 16),
              label: const Text('Add'),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            Icon(
              activeName != null
                  ? LucideIcons.fileText
                  : LucideIcons.fileQuestion,
              size: 13,
              color: AppColors.brandTextMuted,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                activeName != null
                    ? 'Editing: $activeName'
                    : 'Editing: unsaved timeline',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.brandTextMuted,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Spacer(),
            if (widget.onSaveAsTemplate != null)
              TextButton.icon(
                onPressed: widget.onSaveAsTemplate,
                icon: const Icon(LucideIcons.bookmarkPlus, size: 16),
                label: const Text('Save as template'),
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpace.x2),
                  visualDensity: VisualDensity.compact,
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildDisplayMode() {
    final displaySettings = widget.displaySettings;
    final timeline = widget.timeline;
    final theme = widget.theme;
    final currentTaskIndex = widget.currentTaskIndex;
    final elapsedInTask = widget.elapsedInTask;

    switch (displaySettings.mode) {
      case 'horizontal':
        return HorizontalDisplay(
          timeline: timeline,
          displaySettings: displaySettings,
          theme: theme,
          currentTaskIndex: currentTaskIndex,
          elapsedInTask: elapsedInTask,
        );
      case 'multi-row':
        return MultiRowDisplay(
          timeline: timeline,
          displaySettings: displaySettings,
          theme: theme,
          currentTaskIndex: currentTaskIndex,
          elapsedInTask: elapsedInTask,
        );
      case 'auto-pan':
      default:
        return AutoPanDisplay(
          timeline: timeline,
          displaySettings: displaySettings,
          theme: theme,
          currentTaskIndex: currentTaskIndex,
          elapsedInTask: elapsedInTask,
        );
    }
  }

  void _addTask(BuildContext context) {
    final timeline = widget.timeline;
    final isFree = ref.read(schoolProvider).valueOrNull?.isFreeMode ?? false;
    if (isFree && timeline.tasks.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Free plan is limited to 5 tasks. Upgrade for unlimited tasks.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final newTask = Task(
      id: DateTime.now().millisecondsSinceEpoch,
      type: 'text',
      content: 'New Task',
      duration: 30,
    );
    final updated = timeline.copyWith(
      tasks: [...timeline.tasks, newTask],
    );
    ref.read(schoolProvider.notifier).updateTimeline(updated);
  }

  /// Grow or shrink every task card (and the End card) by the given deltas,
  /// clamped to the size limits. One timeline update.
  void _resizeAllCards(int wDelta, int hDelta) {
    final timeline = widget.timeline;
    Task resize(Task t) => t.copyWith(
          width: (t.width + wDelta).clamp(_minCardWidth, _maxCardWidth),
          height: (t.height + hDelta).clamp(_minCardHeight, _maxCardHeight),
        );
    final endCard = timeline.endCard ?? EndCard.initial();
    final updated = timeline.copyWith(
      tasks: timeline.tasks.map(resize).toList(),
      endCard: endCard.copyWith(task: resize(endCard.task)),
    );
    ref.read(schoolProvider.notifier).updateTimeline(updated);
  }

  void _openReorderDialog(BuildContext context) {
    final reordered = List<Task>.from(widget.timeline.tasks);
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Reorder Tasks'),
          content: SizedBox(
            width: 360,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.6,
              ),
              child: ReorderableListView.builder(
                shrinkWrap: true,
                buildDefaultDragHandles: false,
                itemCount: reordered.length,
                onReorder: (oldIndex, newIndex) {
                  setDialogState(() {
                    if (newIndex > oldIndex) newIndex -= 1;
                    final task = reordered.removeAt(oldIndex);
                    reordered.insert(newIndex, task);
                  });
                },
                itemBuilder: (context, index) {
                  final task = reordered[index];
                  final iconData = getIconData(task.icon);
                  return ListTile(
                    key: ValueKey(task.id),
                    leading: Icon(
                      iconData ?? LucideIcons.square,
                      color: AppColors.brandPrimary,
                    ),
                    title: Text(
                      task.content,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: ReorderableDragStartListener(
                      index: index,
                      child: const Icon(LucideIcons.gripVertical,
                          color: AppColors.brandTextMuted),
                    ),
                  );
                },
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                ref.read(schoolProvider.notifier).updateTimeline(
                      widget.timeline.copyWith(tasks: reordered),
                    );
                Navigator.pop(ctx);
              },
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  void _deleteTask(dynamic taskId) {
    final updated = widget.timeline.copyWith(
      tasks: widget.timeline.tasks.where((t) => t.id != taskId).toList(),
    );
    ref.read(schoolProvider.notifier).updateTimeline(updated);
  }

  void _adjustTime(dynamic taskId, int delta) {
    final updated = widget.timeline.copyWith(
      tasks: widget.timeline.tasks.map((t) {
        if (t.id == taskId) {
          return t.copyWith(
              duration: (t.duration + delta).clamp(5, 180));
        }
        return t;
      }).toList(),
    );
    ref.read(schoolProvider.notifier).updateTimeline(updated);
  }

  void _updateStartTime(String time) {
    final updated = widget.timeline.copyWith(startTime: time);
    ref.read(schoolProvider.notifier).updateTimeline(updated);
  }

  EndCard get _endCard => widget.timeline.endCard ?? EndCard.initial();

  void _editEndCard(BuildContext context) {
    final schoolState = ref.read(schoolProvider).valueOrNull;
    final schoolId = schoolState?.school.id;
    if (schoolId == null) return;
    showDialog(
      context: context,
      builder: (_) => TaskEditorModal(
        task: _endCard.task,
        schoolId: schoolId,
        isFreeMode: (schoolState?.isFreeMode ?? false) ||
            (schoolState?.isUsingCachedData ?? false),
        hideDuration: true,
        title: 'Edit End Card',
        onSave: (updatedTask) {
          ref.read(schoolProvider.notifier).updateTimeline(
                widget.timeline
                    .copyWith(endCard: _endCard.copyWith(task: updatedTask)),
              );
        },
      ),
    );
  }

  void _toggleEndCard() {
    ref.read(schoolProvider.notifier).updateTimeline(
          widget.timeline
              .copyWith(endCard: _endCard.copyWith(enabled: !_endCard.enabled)),
        );
  }

  Widget _buildTransitionWidthControl(ActiveTimeline timeline) {
    final matches =
        timeline.tasks.where((t) => t.id == _selectedTransitionId);
    final selected = matches.isEmpty ? null : matches.first;

    if (selected == null) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            Icon(Icons.swap_horiz, size: 18, color: AppColors.brandTextMuted),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Tap a transition above to stretch it and fill the row.',
                style:
                    TextStyle(fontSize: 12, color: AppColors.brandTextMuted),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.swap_horiz,
                  size: 18, color: AppColors.brandTextMuted),
              const SizedBox(width: 8),
              Text(
                'Transition width: ${selected.transitionScale.toStringAsFixed(2)}×',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.brandText,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () =>
                    setState(() => _selectedTransitionId = null),
                child: const Text('Done'),
              ),
            ],
          ),
          Slider(
            value: selected.transitionScale.clamp(0.5, 8.0),
            min: 0.5,
            max: 8.0,
            divisions: 30,
            label: '${selected.transitionScale.toStringAsFixed(2)}×',
            onChanged: (v) => _setTransitionScale(selected.id, v),
          ),
          const Text(
            'Stretches the selected transition (and its road) — no effect on timing.',
            style: TextStyle(fontSize: 11, color: AppColors.brandTextMuted),
          ),
        ],
      ),
    );
  }

  void _setTransitionScale(dynamic taskId, double v) {
    final updated = widget.timeline.copyWith(
      tasks: widget.timeline.tasks
          .map((t) => t.id == taskId ? t.copyWith(transitionScale: v) : t)
          .toList(),
    );
    ref.read(schoolProvider.notifier).updateTimeline(updated);
  }

  void _toggleBreakAfter(dynamic taskId) {
    final updated = widget.timeline.copyWith(
      tasks: widget.timeline.tasks
          .map((t) =>
              t.id == taskId ? t.copyWith(breakAfter: !t.breakAfter) : t)
          .toList(),
    );
    ref.read(schoolProvider.notifier).updateTimeline(updated);
  }

  void _editTask(BuildContext context, Task task) {
    final schoolState = ref.read(schoolProvider).valueOrNull;
    final schoolId = schoolState?.school.id;
    if (schoolId == null) return;
    showDialog(
      context: context,
      builder: (_) => TaskEditorModal(
        task: task,
        schoolId: schoolId,
        isFreeMode: (schoolState?.isFreeMode ?? false) ||
            (schoolState?.isUsingCachedData ?? false),
        onSave: (updatedTask) {
          final updated = widget.timeline.copyWith(
            tasks: widget.timeline.tasks
                .map((t) => t.id == updatedTask.id ? updatedTask : t)
                .toList(),
          );
          ref.read(schoolProvider.notifier).updateTimeline(updated);
        },
      ),
    );
  }
}

class _TaskEditCard extends StatelessWidget {
  final Task task;
  final DisplaySettings displaySettings;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final void Function(int delta) onTimeAdjust;

  const _TaskEditCard({
    required this.task,
    required this.displaySettings,
    required this.onEdit,
    required this.onDelete,
    required this.onTimeAdjust,
  });

  @override
  Widget build(BuildContext context) {
    final iconData = getIconData(task.icon);

    return Container(
      width: 200,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.brandBorder, width: 1.5),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (iconData != null)
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: AppColors.brandPrimaryBg,
                shape: BoxShape.circle,
              ),
              child: Icon(iconData, size: 28, color: AppColors.brandPrimary),
            ),
          const SizedBox(height: 8),
          Text(
            task.content,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.bold),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          // Time controls
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _TimeButton(
                label: '-5',
                enabled: task.duration > 5,
                isDecrease: true,
                onPressed: () => onTimeAdjust(-5),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '${task.duration} min',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.brandTextMuted,
                  ),
                ),
              ),
              _TimeButton(
                label: '+5',
                enabled: task.duration < 180,
                isDecrease: false,
                onPressed: () => onTimeAdjust(5),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Edit/Delete buttons — quiet outlines; colour arrives on intent
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onEdit,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.all(8),
                    minimumSize: const Size(0, 38),
                    foregroundColor: AppColors.brandPrimaryDark,
                  ),
                  child: const Icon(LucideIcons.edit2, size: 16),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: onDelete,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.all(8),
                    minimumSize: const Size(0, 38),
                    foregroundColor: AppColors.brandError,
                    side: BorderSide(
                      color: AppColors.brandError.withValues(alpha: 0.35),
                    ),
                  ),
                  child: const Icon(LucideIcons.trash2, size: 16),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The end ("Home Time") card cell in the editor strip — edit it like a task or
/// hide it. Sits just before the end-time card.
class _EndCardCell extends StatelessWidget {
  final EndCard endCard;
  final VoidCallback onEdit;
  final VoidCallback onToggle;

  const _EndCardCell({
    required this.endCard,
    required this.onEdit,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final task = endCard.task;
    final iconData = getIconData(task.icon);

    return Opacity(
      opacity: endCard.enabled ? 1 : 0.45,
      child: Container(
        width: 200,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.brandBgSubtle,
          border: Border.all(color: AppColors.brandPrimary, width: 2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'End Card',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppColors.brandTextMuted,
              ),
            ),
            const SizedBox(height: 8),
            if (task.type == 'image' && task.imageUrl != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(task.imageUrl!,
                    width: 44, height: 44, fit: BoxFit.cover),
              )
            else if (iconData != null)
              Icon(iconData, size: 44, color: AppColors.brandPrimary),
            const SizedBox(height: 8),
            Text(
              task.content,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: onEdit,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.all(8),
                    ),
                    child: const Icon(LucideIcons.edit2, size: 16),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: onToggle,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: endCard.enabled
                          ? AppColors.brandTextMuted
                          : AppColors.brandSuccess,
                      padding: const EdgeInsets.all(8),
                    ),
                    child: Icon(
                      endCard.enabled ? LucideIcons.eyeOff : LucideIcons.eye,
                      size: 16,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A small toggle in a transition slot that forces a new row to start after the
/// preceding task (multi-row mode).
class _RowBreakToggle extends StatelessWidget {
  final bool active;
  final VoidCallback onTap;

  const _RowBreakToggle({required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: active ? AppColors.brandPrimary : AppColors.brandBgSubtle,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active ? AppColors.brandPrimary : AppColors.brandBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.subdirectory_arrow_left,
              size: 14,
              color: active ? Colors.white : AppColors.brandTextMuted,
            ),
            const SizedBox(width: 4),
            Text(
              'New row',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: active ? Colors.white : AppColors.brandTextMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A labelled −/+ stepper for adjusting one card dimension (width or height)
/// across all cards. Buttons are disabled (null callback) at the clamp edge.
class _SizeStepper extends StatelessWidget {
  final String label;
  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;

  const _SizeStepper({
    required this.label,
    required this.onDecrease,
    required this.onIncrease,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(LucideIcons.scaling, size: 16, color: AppColors.brandTextMuted),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.brandText,
          ),
        ),
        const SizedBox(width: 12),
        OutlinedButton(
          onPressed: onDecrease,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(44, 40),
            padding: EdgeInsets.zero,
          ),
          child: const Icon(LucideIcons.minus, size: 18),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: onIncrease,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(44, 40),
            padding: EdgeInsets.zero,
          ),
          child: const Icon(LucideIcons.plus, size: 18),
        ),
      ],
    );
  }
}

class _TimeButton extends StatelessWidget {
  final String label;
  final bool enabled;
  final bool isDecrease;
  final VoidCallback onPressed;

  const _TimeButton({
    required this.label,
    required this.enabled,
    required this.isDecrease,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 44,
      child: ElevatedButton(
        onPressed: enabled ? onPressed : null,
        style: ElevatedButton.styleFrom(
          padding: EdgeInsets.zero,
          backgroundColor: AppColors.brandPrimaryBg,
          foregroundColor: AppColors.brandPrimaryDark,
          disabledBackgroundColor: Colors.grey.shade200,
          disabledForegroundColor: Colors.grey.shade400,
          elevation: 0,
        ),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
      ),
    );
  }
}

class _StartTimeCard extends StatelessWidget {
  final String startTime;
  final ValueChanged<String> onChanged;

  const _StartTimeCard({required this.startTime, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 120,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.brandPrimaryBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(LucideIcons.clock, size: 32, color: AppColors.brandPrimary),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () async {
              final parts = startTime.split(':').map(int.parse).toList();
              final picked = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(hour: parts[0], minute: parts[1]),
              );
              if (picked != null) {
                onChanged(
                  '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}',
                );
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: AppColors.brandPrimary),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                startTime,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Start',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.brandPrimaryDark,
            ),
          ),
        ],
      ),
    );
  }
}

class _EndTimeCard extends StatelessWidget {
  final String endTime;

  const _EndTimeCard({required this.endTime});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 120,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFDF4E3), // warm amber tint — end of day, not an error
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(LucideIcons.clock, size: 32, color: AppColors.brandAccentDeep),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: AppColors.brandAccentDeep),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              endTime,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'End',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.brandAccentDeep,
            ),
          ),
        ],
      ),
    );
  }
}

/// One task as a full-width row on phones: drag handle, icon, name and
/// computed clock time, inline duration stepper. Swipe left to delete
/// (with confirmation); tap to open the full task editor.
class _MobileTaskRow extends StatelessWidget {
  final Task task;
  final int index;
  final String timeRange;
  final bool isCurrent;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final void Function(int delta) onTimeAdjust;

  const _MobileTaskRow({
    required this.task,
    required this.index,
    required this.timeRange,
    required this.isCurrent,
    required this.onTap,
    required this.onDelete,
    required this.onTimeAdjust,
  });

  @override
  Widget build(BuildContext context) {
    final iconData = getIconData(task.icon);

    return Dismissible(
      key: ValueKey('dismiss-${task.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete task?'),
            content:
                Text('"${task.content}" will be removed from the timeline.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.brandError,
                ),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
        return confirmed ?? false;
      },
      onDismissed: (_) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpace.x4),
        decoration: BoxDecoration(
          color: AppColors.brandError,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: const Icon(LucideIcons.trash2, color: Colors.white, size: 20),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(
            color: isCurrent ? AppColors.brandPrimary : AppColors.brandBorder,
            width: isCurrent ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.x2, vertical: AppSpace.x2),
              child: Row(
                children: [
                  ReorderableDragStartListener(
                    index: index,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: AppSpace.x1),
                      child: Icon(LucideIcons.gripVertical,
                          size: 20, color: AppColors.brandTextMuted),
                    ),
                  ),
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.brandPrimaryBg,
                      border: Border.all(color: AppColors.brandPrimaryMid),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: task.type == 'image' && task.imageUrl != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(9),
                            child: Image.network(task.imageUrl!,
                                fit: BoxFit.cover),
                          )
                        : Icon(iconData ?? LucideIcons.square,
                            size: 20, color: AppColors.brandPrimary),
                  ),
                  const SizedBox(width: AppSpace.x3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.content,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: AppColors.brandText,
                          ),
                        ),
                        Text(
                          timeRange,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.brandTextMuted,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpace.x2),
                  _StepBtn(
                    icon: LucideIcons.minus,
                    enabled: task.duration > 5,
                    onPressed: () => onTimeAdjust(-5),
                  ),
                  SizedBox(
                    width: 42,
                    child: Text(
                      '${task.duration}m',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: AppColors.brandText,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  _StepBtn(
                    icon: LucideIcons.plus,
                    enabled: task.duration < 180,
                    onPressed: () => onTimeAdjust(5),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round 40px stepper button used by the mobile task rows.
class _StepBtn extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onPressed;

  const _StepBtn({
    required this.icon,
    required this.enabled,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      height: 40,
      child: OutlinedButton(
        onPressed: enabled ? onPressed : null,
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: const Size(40, 40),
          shape: const CircleBorder(),
          side: const BorderSide(color: AppColors.brandBorder),
          foregroundColor: AppColors.brandPrimaryDark,
        ),
        child: Icon(icon, size: 16),
      ),
    );
  }
}

/// Start/End clock rows bracketing the mobile task list.
class _MobileTimeRow extends StatelessWidget {
  final String label;
  final String time;
  final Color accent;
  final Color background;
  final VoidCallback? onTap;

  const _MobileTimeRow({
    required this.label,
    required this.time,
    required this.accent,
    required this.background,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.x3, vertical: AppSpace.x2),
          child: Row(
            children: [
              Icon(LucideIcons.clock, size: 18, color: accent),
              const SizedBox(width: AppSpace.x2),
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: accent,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.x2, vertical: AppSpace.x1),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: accent),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  time,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: AppColors.brandText,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: AppSpace.x2),
                Icon(LucideIcons.pencil, size: 14, color: accent),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The end ("Home Time") card as a mobile row: tap to edit, eye to toggle.
class _MobileEndCardRow extends StatelessWidget {
  final EndCard endCard;
  final VoidCallback onEdit;
  final VoidCallback onToggle;

  const _MobileEndCardRow({
    required this.endCard,
    required this.onEdit,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final task = endCard.task;
    final iconData = getIconData(task.icon);

    return Opacity(
      opacity: endCard.enabled ? 1 : 0.5,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.brandBgSubtle,
          border: Border.all(color: AppColors.brandPrimary),
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onEdit,
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.x2, vertical: AppSpace.x1),
              child: Row(
                children: [
                  const SizedBox(width: AppSpace.x1),
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: AppColors.brandPrimaryMid),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: task.type == 'image' && task.imageUrl != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(9),
                            child: Image.network(task.imageUrl!,
                                fit: BoxFit.cover),
                          )
                        : Icon(iconData ?? LucideIcons.home,
                            size: 20, color: AppColors.brandPrimary),
                  ),
                  const SizedBox(width: AppSpace.x3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'End card',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppColors.brandTextMuted,
                          ),
                        ),
                        Text(
                          task.content,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: AppColors.brandText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: onToggle,
                    tooltip: endCard.enabled ? 'Hide end card' : 'Show end card',
                    icon: Icon(
                      endCard.enabled ? LucideIcons.eyeOff : LucideIcons.eye,
                      size: 18,
                      color: AppColors.brandTextMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

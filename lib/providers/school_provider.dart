import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/school.dart';
import '../models/display_settings.dart';
import '../models/active_timeline.dart';
import '../models/template.dart';
import '../models/task.dart';
import '../models/end_card.dart';
import '../models/weekly_schedule.dart';
import '../models/theme_config.dart';
import '../data/defaults.dart';
import '../data/preset_themes.dart';
import '../utils/time_utils.dart';
import 'auth_provider.dart';
import 'membership_provider.dart';
import 'schedule_cache.dart';

final schoolProvider =
    AsyncNotifierProvider<SchoolNotifier, SchoolState?>(() => SchoolNotifier());

class SchoolState {
  final School school;
  final DisplaySettings displaySettings;
  final ActiveTimeline timeline;
  final List<TaskTemplate> templates;
  final WeeklySchedule weeklySchedule;
  final String currentTheme;
  final List<ThemeConfig> customThemes;
  final String? activeTemplateId;
  final bool hasUnsavedChanges;
  final bool isSaving;
  final bool isFreeMode;
  final bool isSessionOnlyMode;
  final bool isUsingCachedData;

  SchoolState({
    required this.school,
    this.displaySettings = const DisplaySettings(),
    required this.timeline,
    this.templates = const [],
    required this.weeklySchedule,
    this.currentTheme = 'routine-ready',
    this.customThemes = const [],
    this.activeTemplateId,
    this.hasUnsavedChanges = false,
    this.isSaving = false,
    this.isFreeMode = false,
    this.isSessionOnlyMode = false,
    this.isUsingCachedData = false,
  });

  SchoolState copyWith({
    School? school,
    DisplaySettings? displaySettings,
    ActiveTimeline? timeline,
    List<TaskTemplate>? templates,
    WeeklySchedule? weeklySchedule,
    String? currentTheme,
    List<ThemeConfig>? customThemes,
    String? activeTemplateId,
    bool? hasUnsavedChanges,
    bool? isSaving,
    bool? isFreeMode,
    bool? isSessionOnlyMode,
    bool? isUsingCachedData,
  }) {
    return SchoolState(
      school: school ?? this.school,
      displaySettings: displaySettings ?? this.displaySettings,
      timeline: timeline ?? this.timeline,
      templates: templates ?? this.templates,
      weeklySchedule: weeklySchedule ?? this.weeklySchedule,
      currentTheme: currentTheme ?? this.currentTheme,
      customThemes: customThemes ?? this.customThemes,
      activeTemplateId: activeTemplateId ?? this.activeTemplateId,
      hasUnsavedChanges: hasUnsavedChanges ?? this.hasUnsavedChanges,
      isSaving: isSaving ?? this.isSaving,
      isFreeMode: isFreeMode ?? this.isFreeMode,
      isSessionOnlyMode: isSessionOnlyMode ?? this.isSessionOnlyMode,
      isUsingCachedData: isUsingCachedData ?? this.isUsingCachedData,
    );
  }
}

class SchoolNotifier extends AsyncNotifier<SchoolState?> {
  SupabaseClient get _client => ref.read(supabaseClientProvider);

  // Debounce timers — prevents hammering Supabase on rapid changes (e.g. slider drags)
  Timer? _displaySettingsDebounce;
  Timer? _timelineDebounce;
  Timer? _customThemesDebounce;
  static const _debounceDelay = Duration(milliseconds: 800);

  @override
  Future<SchoolState?> build() async {
    // Cancel any debounced saves left over from a previous build (e.g. a
    // classroom switch or auth change). Without this, a pending timer could fire
    // after the switch and write the *old* classroom's timeline against the
    // *new* classroom's school_id — corrupting the newly loaded classroom.
    _displaySettingsDebounce?.cancel();
    _timelineDebounce?.cancel();
    _customThemesDebounce?.cancel();
    ref.onDispose(() {
      _displaySettingsDebounce?.cancel();
      _timelineDebounce?.cancel();
      _customThemesDebounce?.cancel();
    });

    final userId = ref.watch(currentUserIdProvider);
    if (userId == null) return null;

    // Load cached display data first so the display has something to show immediately
    final cachedState = await _loadFromCache();
    if (cachedState != null) {
      state = AsyncData(cachedState);
    }

    try {
      // If a classroom is selected (org-based flow), load by classroom ID
      final selectedClassroom = ref.watch(selectedClassroomProvider);
      SchoolState? result;
      if (selectedClassroom != null) {
        result = await _loadByClassroomId(selectedClassroom.id);
      } else {
        // Legacy flow: load by owner_id (for users without org membership)
        result = await _loadAllData(userId);
      }

      if (result != null) {
        // Cache display-critical data for offline resilience
        _cacheDisplayData(result);
        return result;
      }

      // Supabase returned null (no school found) — keep cache if available
      return cachedState;
    } catch (e) {
      // Supabase failed — fall back to cached data silently
      if (cachedState != null) return cachedState;
      rethrow;
    }
  }

  /// Build a minimal SchoolState from cached timeline + display settings.
  Future<SchoolState?> _loadFromCache() async {
    final timeline = await ScheduleCache.loadTimeline();
    if (timeline == null) return null;

    final dsData = await ScheduleCache.loadDisplaySettings();

    return SchoolState(
      school: School(
        id: 'cached',
        ownerId: '',
        schoolName: '',
        className: '',
        teacherName: '',
      ),
      timeline: timeline,
      displaySettings: dsData?.settings ?? const DisplaySettings(),
      currentTheme: dsData?.currentTheme ?? 'routine-ready',
      customThemes: dsData?.customThemes ?? const [],
      weeklySchedule: WeeklySchedule(),
      isUsingCachedData: true,
    );
  }

  /// Cache display-critical data (fire-and-forget).
  void _cacheDisplayData(SchoolState schoolState) {
    ScheduleCache.saveAll(
      schoolState.timeline,
      schoolState.displaySettings,
      schoolState.currentTheme,
      schoolState.customThemes,
    );
  }

  /// Re-fetch all data from Supabase (e.g. after realtime reconnection).
  Future<void> reload() async {
    final current = state.valueOrNull;
    if (current != null && current.isFreeMode) return; // Free mode: no DB to reload from

    try {
      final selectedClassroom = ref.read(selectedClassroomProvider);
      SchoolState? result;
      if (selectedClassroom != null) {
        result = await _loadByClassroomId(selectedClassroom.id);
      } else {
        final uid = ref.read(currentUserIdProvider);
        if (uid == null) return;
        result = await _loadAllData(uid);
      }

      if (result != null) {
        _cacheDisplayData(result);
        state = AsyncData(result);
      }
    } catch (_) {
      // Reload failed (network down) — keep current state (may be cached)
    }
  }

  /// Enable session-only mode (staff/non-owner edits don't persist).
  void enableSessionOnlyMode() {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(isSessionOnlyMode: true));
  }

  /// Initialize in-memory-only state for free tier users (no DB reads/writes).
  void initFreeMode() {
    if (state.valueOrNull != null) return; // Already initialized
    state = AsyncData(SchoolState(
      school: School(
        id: 'free-local',
        ownerId: '',
        schoolName: '',
        className: '',
        teacherName: '',
      ),
      timeline: defaultTimelineConfig,
      weeklySchedule: WeeklySchedule(),
      isFreeMode: true,
    ));
  }

  /// Load all data for a specific classroom (org-based flow).
  Future<SchoolState?> _loadByClassroomId(String classroomId) async {
    final schoolRes = await _client
        .from('schools')
        .select()
        .eq('id', classroomId)
        .limit(1)
        .maybeSingle();

    if (schoolRes == null) return null;

    final school = School.fromJson(schoolRes);
    return _loadSchoolData(school);
  }

  Future<SchoolState?> _loadAllData(String userId) async {
    // 1. Load school
    final schoolRes = await _client
        .from('schools')
        .select()
        .eq('owner_id', userId)
        .limit(1)
        .maybeSingle();

    if (schoolRes == null) return null;

    final school = School.fromJson(schoolRes);
    return _loadSchoolData(school);
  }

  Future<SchoolState?> _loadSchoolData(School school) async {
    // 2. Load display settings
    final dsRes = await _client
        .from('display_settings')
        .select()
        .eq('school_id', school.id)
        .limit(1)
        .maybeSingle();

    // Classroom-wide settings (mode/transition/width/height authoritative; the
    // other columns act as defaults for ad-hoc timelines / new templates).
    final globalSettings =
        dsRes != null ? DisplaySettings.fromDbJson(dsRes) : const DisplaySettings();
    final defaultTheme =
        dsRes != null ? (dsRes['current_theme'] as String? ?? 'routine-ready') : 'routine-ready';

    // 3. Load templates with tasks — two queries instead of 1+N.
    final templatesRes = await _client
        .from('templates')
        .select()
        .eq('school_id', school.id)
        .order('position', ascending: true);

    final templateList = templatesRes as List;
    final templateIds = templateList.map((t) => t['id'] as String).toList();

    // Fetch all tasks for every template in a single round-trip, then group.
    final Map<String, List<Map<String, dynamic>>> tasksByTemplate = {};
    if (templateIds.isNotEmpty) {
      final allTasksRes = await _client
          .from('tasks')
          .select()
          .inFilter('template_id', templateIds)
          .order('sort_order', ascending: true);

      for (final task in (allTasksRes as List)) {
        final tid = task['template_id'] as String;
        tasksByTemplate.putIfAbsent(tid, () => []).add(task as Map<String, dynamic>);
      }
    }

    final templates = <TaskTemplate>[];
    for (final t in templateList) {
      final tId = t['id'] as String;
      final tSettingsJson = t['settings_json'];
      templates.add(TaskTemplate(
        id: tId,
        name: t['name'] ?? 'Untitled',
        startTime: t['start_time'] ?? '08:00',
        endTime: t['end_time'] ?? '10:30',
        tasks: (tasksByTemplate[tId] ?? []).map((task) => Task(
          id: task['id'],
          type: task['type'] ?? 'text',
          content: task['content'] ?? 'New Task',
          duration: task['duration'] ?? 30,
          imageUrl: task['image_url'],
          icon: task['icon'],
          width: task['width'] ?? 200,
          height: task['height'] ?? 160,
          breakAfter: task['break_after'] ?? false,
          transitionScale:
              (task['transition_scale'] as num?)?.toDouble() ?? 1.0,
        )).toList(),
        settings: tSettingsJson is Map<String, dynamic>
            ? DisplaySettings.fromDbJson(tSettingsJson)
            : const DisplaySettings(),
        theme: t['current_theme'] as String?,
        endCard: t['end_card_json'] is Map<String, dynamic>
            ? EndCard.fromJson(t['end_card_json'])
            : null,
      ));
    }

    // 4. Load active timeline
    final atRes = await _client
        .from('active_timeline')
        .select()
        .eq('school_id', school.id)
        .limit(1)
        .maybeSingle();

    final atSettingsJson = atRes?['settings_json'];
    final atSettings = atSettingsJson is Map<String, dynamic>
        ? DisplaySettings.fromDbJson(atSettingsJson)
        : null;
    final atTheme = atRes?['current_theme'] as String?;
    final atEndCard = atRes?['end_card_json'] is Map<String, dynamic>
        ? EndCard.fromJson(atRes!['end_card_json'])
        : null;

    final timeline = atRes != null
        ? ActiveTimeline(
            startTime: atRes['start_time'] ?? '08:00',
            endTime: atRes['end_time'] ?? '10:30',
            tasks: ((atRes['tasks_json'] ?? []) as List)
                .map((t) => Task.fromJson(t as Map<String, dynamic>))
                .toList(),
            settings: atSettings,
            theme: atTheme,
            endCard: atEndCard,
          )
        : defaultTimelineConfig;

    final activeTemplateId = atRes?['template_id'] as String?;

    // Resolve the settings the display renders: per-template values (from the
    // active_timeline snapshot, else the active template) with classroom-wide
    // fields forced from globalSettings.
    final activeTemplate = activeTemplateId != null
        ? templates.where((t) => t.id.toString() == activeTemplateId).firstOrNull
        : null;
    final perTemplateSettings =
        atSettings ?? activeTemplate?.settings ?? globalSettings;
    final displaySettings = perTemplateSettings.withGlobalsFrom(globalSettings);
    final currentTheme = atTheme ?? activeTemplate?.theme ?? defaultTheme;

    // 5. Load weekly schedule
    final wsRes = await _client
        .from('weekly_schedules')
        .select()
        .eq('school_id', school.id)
        .limit(1)
        .maybeSingle();

    final weeklySchedule =
        wsRes != null ? WeeklySchedule.fromJson(wsRes) : WeeklySchedule();

    // 6. Load custom themes
    final ctRes = await _client
        .from('custom_themes')
        .select()
        .eq('school_id', school.id)
        .order('created_at', ascending: true);

    final customThemes = (ctRes as List).map((t) {
      final base = presetThemes['routine-ready']!;
      return base.copyWith(
        id: t['id'],
        name: t['name'] ?? 'Custom Theme',
        emoji: t['emoji'] ?? '\u{1F3A8}',
        cardBgColor: t['card_bg'],
        cardBorderColor: t['card_border'],
        cardBorderWidth: t['card_border_width'],
        bgGradientFrom: t['page_bg'] ?? base.bgGradientFrom,
        bgGradientTo: t['page_gradient'] ?? base.bgGradientTo,
        fontFamily: t['font_family'] ?? 'sans-serif',
        tickPastColor: t['dot_completed'] ?? base.tickPastColor,
        tickCurrentColor: t['dot_current'] ?? base.tickCurrentColor,
        tickFutureColor: t['dot_upcoming'] ?? base.tickFutureColor,
      );
    }).toList();

    var result = SchoolState(
      school: school,
      displaySettings: displaySettings,
      timeline: timeline,
      templates: templates,
      weeklySchedule: weeklySchedule,
      currentTheme: currentTheme,
      customThemes: customThemes,
      activeTemplateId: activeTemplateId,
    );

    // Auto-load today's template from weekly schedule
    final todayKey = getDayKey(DateTime.now().weekday);
    final todayTemplateId =
        todayKey != null ? weeklySchedule.getForDay(todayKey) : null;
    if (todayTemplateId != null && todayTemplateId != activeTemplateId) {
      final todayTemplate = templates
          .where((t) => t.id.toString() == todayTemplateId)
          .firstOrNull;
      if (todayTemplate != null) {
        final autoTimeline = ActiveTimeline(
          startTime: todayTemplate.startTime,
          endTime: todayTemplate.endTime,
          tasks: todayTemplate.tasks
              .map((t) => Task.fromJson(t.toJson()))
              .toList(),
          settings: todayTemplate.settings,
          theme: todayTemplate.theme,
          endCard: todayTemplate.endCard,
        );
        result = result.copyWith(
          timeline: autoTimeline,
          activeTemplateId: todayTemplateId,
          // The template's settings/theme follow it onto the display.
          displaySettings: todayTemplate.settings.withGlobalsFrom(globalSettings),
          currentTheme: todayTemplate.theme ?? defaultTheme,
        );
        // Persist the auto-loaded timeline (incl. its settings snapshot)
        _autoSaveTimeline(school.id, autoTimeline, todayTemplateId);
      }
    }

    return result;
  }

  Future<void> _autoSaveTimeline(
      String schoolId, ActiveTimeline timeline, String? templateId) async {
    final payload = {
      'school_id': schoolId,
      'template_id': templateId,
      'start_time': timeline.startTime,
      'end_time': timeline.endTime,
      'tasks_json': timeline.tasks.map((t) => t.toJson()).toList(),
      'settings_json': timeline.settings?.toTemplateDbJson(),
      'current_theme': timeline.theme,
      'end_card_json': timeline.endCard?.toJson(),
    };

    await _client
        .from('active_timeline')
        .upsert(payload, onConflict: 'school_id');
  }

  Future<void> createSchool({
    required String userId,
    required String schoolName,
    required String className,
    required String teacherName,
    String deviceName = 'Display 1',
  }) async {
    final res = await _client
        .from('schools')
        .insert({
          'owner_id': userId,
          'school_name': schoolName,
          'class_name': className,
          'teacher_name': teacherName,
          'device_name': deviceName,
        })
        .select()
        .single();

    final school = School.fromJson(res);

    // Create default display settings
    await _client.from('display_settings').insert({
      'school_id': school.id,
      'current_theme': 'routine-ready',
    });

    // Create default template with tasks
    final templateRes = await _client
        .from('templates')
        .insert({
          'school_id': school.id,
          'name': 'Template 1',
          'start_time': '08:00',
          'end_time': '10:30',
          'settings_json': const DisplaySettings().toTemplateDbJson(),
          'current_theme': 'routine-ready',
          'end_card_json': EndCard.initial().toJson(),
        })
        .select()
        .single();

    await _client.from('tasks').insert(
      defaultTasks
          .asMap()
          .entries
          .map((e) => {
                'template_id': templateRes['id'],
                'sort_order': e.key,
                'type': e.value.type,
                'content': e.value.content,
                'duration': e.value.duration,
                'width': e.value.width,
                'height': e.value.height,
                'break_after': e.value.breakAfter,
                'transition_scale': e.value.transitionScale,
              })
          .toList(),
    );

    // Create active timeline
    await _client.from('active_timeline').insert({
      'school_id': school.id,
      'template_id': templateRes['id'],
      'start_time': '08:00',
      'end_time': '10:30',
      'tasks_json': defaultTasks.map((t) => t.toJson()).toList(),
      'settings_json': const DisplaySettings().toTemplateDbJson(),
      'current_theme': 'routine-ready',
      'end_card_json': EndCard.initial().toJson(),
    });

    // Create weekly schedule
    await _client.from('weekly_schedules').insert({
      'school_id': school.id,
    });

    ref.invalidateSelf();
  }

  void updateTimeline(ActiveTimeline timeline) {
    final current = state.valueOrNull;
    if (current == null) return;

    // Keep the active template's in-memory copy in sync so a later reload /
    // template switch / saveAll reflects task, time and end-card edits. Without
    // this, edits (e.g. card size, transition scale) live only on active_timeline
    // and are lost when saveAll rewrites templates from a stale copy. Mirrors the
    // sync already done in updateDisplaySettings / updateCurrentTheme.
    final activeId = current.activeTemplateId;
    final templates = activeId != null
        ? current.templates
            .map((t) => t.id.toString() == activeId
                ? t.copyWith(
                    tasks: timeline.tasks,
                    startTime: timeline.startTime,
                    endTime: timeline.endTime,
                    endCard: timeline.endCard,
                  )
                : t)
            .toList()
        : current.templates;

    state = AsyncData(current.copyWith(
      timeline: timeline,
      templates: templates,
      hasUnsavedChanges: true,
      isUsingCachedData: false,
    ));
    ScheduleCache.saveTimeline(timeline);
    _timelineDebounce?.cancel();
    _timelineDebounce = Timer(_debounceDelay, () {
      _saveTimelineToDb(timeline, current.activeTemplateId);
    });
  }

  /// Updates the resolved display settings in memory (drives the live admin
  /// preview + offline cache) and auto-saves (debounced): the classroom-wide
  /// fields go to `display_settings`; the per-template fields follow the active
  /// template (and are always snapshotted onto `active_timeline` for the
  /// display, realtime peers and offline cache).
  void updateDisplaySettings(DisplaySettings settings) {
    final current = state.valueOrNull;
    if (current == null) return;

    // Keep the active template's in-memory settings in sync so reloads + saveAll
    // reflect the change ("the settings follow the template").
    final activeId = current.activeTemplateId;
    final templates = activeId != null
        ? current.templates
            .map((t) => t.id.toString() == activeId
                ? t.copyWith(settings: settings, theme: current.currentTheme)
                : t)
            .toList()
        : current.templates;

    state = AsyncData(current.copyWith(
      displaySettings: settings,
      templates: templates,
      isUsingCachedData: false,
    ));
    ScheduleCache.saveDisplaySettings(settings, current.currentTheme, current.customThemes);

    _displaySettingsDebounce?.cancel();
    _displaySettingsDebounce = Timer(_debounceDelay, () {
      _persistSettingsEdit(settings, current.currentTheme, activeId);
    });
  }

  /// Writes a settings/theme edit to its homes: globals → `display_settings`,
  /// per-template → the active template (when DB-backed) + the `active_timeline`
  /// snapshot.
  Future<void> _persistSettingsEdit(
      DisplaySettings settings, String theme, String? activeTemplateId) async {
    if (_skipDbWrites) return;
    await _saveGlobalDisplaySettingsToDb(settings);
    if (activeTemplateId != null) {
      await _saveTemplateSettingsToDb(activeTemplateId, settings, theme);
    }
    await _saveTimelineSnapshotToDb(settings, theme);
  }

  /// Immediately persists the current display settings, cancelling the pending
  /// debounce. Called when the settings dialog closes so a quick reload straight
  /// after doesn't drop the last change (the 800ms debounce would otherwise
  /// still be waiting). No-op when saving is unavailable (free/staff session).
  void flushDisplaySettings() {
    final current = state.valueOrNull;
    if (current == null || _skipDbWrites) return;
    _displaySettingsDebounce?.cancel();
    _persistSettingsEdit(
        current.displaySettings, current.currentTheme, current.activeTemplateId);
  }

  /// Flushes any pending settings edit immediately. Throws if saving is
  /// unavailable so the dialog can surface why nothing persisted.
  Future<void> saveDisplaySettingsNow() async {
    final current = state.valueOrNull;
    if (current == null) return;
    if (current.isFreeMode) {
      throw StateError('Saving is unavailable on the free plan.');
    }
    if (current.isSessionOnlyMode) {
      throw StateError("Staff sessions don't save changes.");
    }
    _displaySettingsDebounce?.cancel();
    await _persistSettingsEdit(
        current.displaySettings, current.currentTheme, current.activeTemplateId);
  }

  void updateCurrentTheme(String themeId) {
    final current = state.valueOrNull;
    if (current == null) return;

    final activeId = current.activeTemplateId;
    final templates = activeId != null
        ? current.templates
            .map((t) =>
                t.id.toString() == activeId ? t.copyWith(theme: themeId) : t)
            .toList()
        : current.templates;

    state = AsyncData(current.copyWith(
      currentTheme: themeId,
      templates: templates,
      isUsingCachedData: false,
    ));
    ScheduleCache.saveDisplaySettings(current.displaySettings, themeId, current.customThemes);
    _displaySettingsDebounce?.cancel();
    _displaySettingsDebounce = Timer(_debounceDelay, () {
      _persistSettingsEdit(current.displaySettings, themeId, activeId);
    });
  }

  /// Loads a template into the active timeline, applying its per-template
  /// settings + theme (classroom-wide fields stay as the screen's). Used by the
  /// "Load" button and day-of-week auto-load.
  void loadTemplate(TaskTemplate template) {
    final current = state.valueOrNull;
    if (current == null) return;

    final newTimeline = ActiveTimeline(
      startTime: template.startTime,
      endTime: template.endTime,
      tasks: template.tasks.map((t) => Task.fromJson(t.toJson())).toList(),
      settings: template.settings,
      theme: template.theme,
      endCard: template.endCard,
    );
    final resolved = template.settings.withGlobalsFrom(current.displaySettings);
    final theme = template.theme ?? current.currentTheme;

    state = AsyncData(current.copyWith(
      timeline: newTimeline,
      displaySettings: resolved,
      currentTheme: theme,
      activeTemplateId: template.id.toString(),
      hasUnsavedChanges: true,
      isUsingCachedData: false,
    ));
    ScheduleCache.saveAll(newTimeline, resolved, theme, current.customThemes);
    _timelineDebounce?.cancel();
    _timelineDebounce = Timer(_debounceDelay, () {
      _saveTimelineToDb(newTimeline, template.id.toString());
    });
  }

  /// Realtime: merge only the classroom-wide fields from a remote
  /// `display_settings` change into the resolved settings (no DB write-back).
  void applyRemoteGlobals(Map<String, dynamic> row) {
    final current = state.valueOrNull;
    if (current == null) return;
    final resolved = current.displaySettings.copyWith(
      mode: row['mode'] as String?,
      transitionType: row['transition_type'] as String?,
      width: row['width'] as int?,
      height: row['height'] as int?,
    );
    state = AsyncData(current.copyWith(
      displaySettings: resolved,
      isUsingCachedData: false,
    ));
    ScheduleCache.saveDisplaySettings(
        resolved, current.currentTheme, current.customThemes);
  }

  /// Realtime: apply a remote `active_timeline` change — tasks plus the
  /// per-template settings/theme snapshot (no DB write-back).
  void applyRemoteTimeline(ActiveTimeline snapshot) {
    final current = state.valueOrNull;
    if (current == null) return;
    final resolved = snapshot.settings != null
        ? snapshot.settings!.withGlobalsFrom(current.displaySettings)
        : current.displaySettings;
    final theme = snapshot.theme ?? current.currentTheme;
    state = AsyncData(current.copyWith(
      timeline: snapshot,
      displaySettings: resolved,
      currentTheme: theme,
      isUsingCachedData: false,
    ));
    ScheduleCache.saveAll(snapshot, resolved, theme, current.customThemes);
  }

  void updateTemplates(List<TaskTemplate> templates) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(
      templates: templates,
      hasUnsavedChanges: true,
    ));
  }

  /// Renames a saved template in place. Marks unsaved; persisted on saveAll.
  void renameTemplate(dynamic id, String newName) {
    final current = state.valueOrNull;
    if (current == null) return;
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    final updated = current.templates
        .map((t) => t.id.toString() == id.toString()
            ? t.copyWith(name: trimmed)
            : t)
        .toList();
    updateTemplates(updated);
  }

  /// Duplicates a saved template, inserting the copy directly after the
  /// original with an auto-incremented name ("Monday" -> "Monday 1"). The copy
  /// gets a fresh client-side id; a real id is assigned by the DB on save.
  void duplicateTemplate(dynamic id) {
    final current = state.valueOrNull;
    if (current == null) return;
    final templates = current.templates;
    final index = templates.indexWhere((t) => t.id.toString() == id.toString());
    if (index < 0) return;
    final source = templates[index];

    final existingNames = templates.map((t) => t.name).toSet();
    final newName = _nextDuplicateName(source.name, existingNames);

    final copy = source.copyWith(
      id: 'new-${DateTime.now().microsecondsSinceEpoch}',
      name: newName,
      tasks: source.tasks.map((t) => t.copyWith()).toList(),
    );

    final updated = [...templates];
    updated.insert(index + 1, copy);
    updateTemplates(updated);
  }

  /// Moves a saved template within the list (display order only).
  void reorderTemplates(int oldIndex, int newIndex) {
    final current = state.valueOrNull;
    if (current == null) return;
    final templates = [...current.templates];
    if (oldIndex < 0 || oldIndex >= templates.length) return;
    if (newIndex < 0 || newIndex >= templates.length) return;
    final moved = templates.removeAt(oldIndex);
    templates.insert(newIndex, moved);
    updateTemplates(templates);
  }

  /// Picks the lowest-numbered free name of the form "$base $n". Strips an
  /// existing trailing number so duplicating "Monday 1" yields "Monday 2".
  String _nextDuplicateName(String name, Set<String> existing) {
    final match = RegExp(r'^(.*?)\s+\d+$').firstMatch(name);
    final base = (match != null ? match.group(1)! : name).trim();
    var n = 1;
    while (existing.contains('$base $n')) {
      n++;
    }
    return '$base $n';
  }

  void updateWeeklySchedule(WeeklySchedule schedule) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(
      weeklySchedule: schedule,
      hasUnsavedChanges: true,
    ));
  }

  void updateCustomThemes(List<ThemeConfig> themes) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(customThemes: themes));
    _customThemesDebounce?.cancel();
    _customThemesDebounce = Timer(_debounceDelay, () {
      _saveCustomThemesToDb(themes);
    });
  }

  void setActiveTemplateId(String? id) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(activeTemplateId: id));
  }

  Future<void> saveAll() async {
    // Cancel any pending debounced saves — we're saving everything now
    _displaySettingsDebounce?.cancel();
    _timelineDebounce?.cancel();
    _customThemesDebounce?.cancel();

    final current = state.valueOrNull;
    if (current == null) return;

    state = AsyncData(current.copyWith(isSaving: true));
    final savingState = state.valueOrNull;

    try {
      final idMap = await _saveTemplatesToDb(current.templates);

      final remappedTemplates = current.templates
          .map((t) => t.copyWith(id: idMap[t.id.toString()] ?? t.id))
          .toList();

      final remappedSchedule = current.weeklySchedule.remapIds(idMap);

      final newActiveId = current.activeTemplateId != null &&
              idMap.containsKey(current.activeTemplateId!)
          ? idMap[current.activeTemplateId!]
          : current.activeTemplateId;

      await Future.wait([
        _saveWeeklyScheduleToDb(remappedSchedule),
        // Persists the timeline incl. its per-template settings/theme snapshot.
        _saveTimelineConfigToDb(current.timeline, newActiveId),
        // Also persist classroom-wide settings + custom themes here: their
        // debounces were cancelled above, so without these their pending changes
        // would be dropped when the user clicks "Save Changes". (Per-template
        // settings ride along on _saveTemplatesToDb + the timeline snapshot.)
        _saveGlobalDisplaySettingsToDb(current.displaySettings),
        _saveCustomThemesToDb(current.customThemes),
      ]);

      // The save above ran against the pre-save snapshot. If a user edit or a
      // realtime update landed while it was in flight, the state object will
      // have been replaced — rebuilding from the stale `current` would silently
      // drop those changes and (worse) mark them saved. Detect that and, when it
      // happens, keep the newer state, apply only the id remap so references
      // stay valid, and leave it marked dirty so the new edits get persisted.
      final latest = state.valueOrNull ?? current;
      if (identical(latest, savingState)) {
        state = AsyncData(current.copyWith(
          templates: remappedTemplates,
          weeklySchedule: remappedSchedule,
          activeTemplateId: newActiveId,
          hasUnsavedChanges: false,
          isSaving: false,
        ));
      } else {
        state = AsyncData(latest.copyWith(
          templates: latest.templates
              .map((t) => t.copyWith(id: idMap[t.id.toString()] ?? t.id))
              .toList(),
          weeklySchedule: latest.weeklySchedule.remapIds(idMap),
          activeTemplateId: idMap[latest.activeTemplateId] ?? latest.activeTemplateId,
          hasUnsavedChanges: true,
          isSaving: false,
        ));
      }
    } catch (e) {
      final latest = state.valueOrNull ?? current;
      state = AsyncData(latest.copyWith(isSaving: false));
      rethrow;
    }
  }

  Future<void> updateSchoolInfo({
    required String schoolName,
    required String className,
    required String teacherName,
    String? deviceName,
  }) async {
    if (_skipDbWrites) return;
    final current = state.valueOrNull;
    if (current == null) return;

    await _client.from('schools').update({
      'school_name': schoolName,
      'class_name': className,
      'teacher_name': teacherName,
      if (deviceName != null) 'device_name': deviceName, // ignore: use_null_aware_elements
    }).eq('id', current.school.id);

    state = AsyncData(current.copyWith(
      school: current.school.copyWith(
        schoolName: schoolName,
        className: className,
        teacherName: teacherName,
        deviceName: deviceName,
      ),
    ));
  }

  Future<void> resetAll() async {
    if (_skipDbWrites) return;
    final current = state.valueOrNull;
    if (current == null) return;
    await _client.from('schools').delete().eq('id', current.school.id);
    ref.invalidateSelf();
  }

  Map<String, dynamic> exportBackup() {
    final current = state.valueOrNull;
    if (current == null) return {};

    return {
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'school': current.school.toJson(),
      'displaySettings': current.displaySettings.toDbJson(),
      'currentTheme': current.currentTheme,
      'timeline': current.timeline.toJson(),
      'templates': current.templates.map((t) => t.toJson()).toList(),
      'weeklySchedule': current.weeklySchedule.toJson(),
      'customThemes': current.customThemes.map((t) => t.toJson()).toList(),
    };
  }

  Future<void> importBackup(Map<String, dynamic> data) async {
    final current = state.valueOrNull;
    if (current == null) return;

    final timeline = ActiveTimeline.fromJson(
        data['timeline'] as Map<String, dynamic>? ?? {});
    final displaySettings = DisplaySettings.fromDbJson(
        data['displaySettings'] as Map<String, dynamic>? ?? {});
    final currentTheme = data['currentTheme'] as String? ?? 'routine-ready';
    final templates = ((data['templates'] as List?) ?? [])
        .map((t) => TaskTemplate.fromJson(t as Map<String, dynamic>))
        .toList();
    final weeklySchedule = WeeklySchedule.fromJson(
        data['weeklySchedule'] as Map<String, dynamic>? ?? {});
    final customThemes = ((data['customThemes'] as List?) ?? [])
        .map((t) => ThemeConfig.fromJson(t as Map<String, dynamic>))
        .toList();

    state = AsyncData(current.copyWith(
      timeline: timeline,
      displaySettings: displaySettings,
      currentTheme: currentTheme,
      templates: templates,
      weeklySchedule: weeklySchedule,
      customThemes: customThemes,
      hasUnsavedChanges: true,
    ));

    // Persist everything
    await Future.wait([
      _saveDisplaySettingsToDb(displaySettings, currentTheme),
      _saveTimelineToDb(timeline, null),
      _saveCustomThemesToDb(customThemes),
    ]);
    final idMap = await _saveTemplatesToDb(templates);
    final remappedSchedule = weeklySchedule.remapIds(idMap);
    await _saveWeeklyScheduleToDb(remappedSchedule);

    state = AsyncData(current.copyWith(
      timeline: timeline,
      displaySettings: displaySettings,
      currentTheme: currentTheme,
      templates: templates,
      weeklySchedule: remappedSchedule,
      customThemes: customThemes,
      hasUnsavedChanges: false,
    ));
  }

  // --- Private DB helpers ---

  /// Returns true if DB writes should be skipped (free tier).
  bool get _skipDbWrites =>
      (state.valueOrNull?.isFreeMode ?? false) ||
      (state.valueOrNull?.isSessionOnlyMode ?? false) ||
      (state.valueOrNull?.isUsingCachedData ?? false);

  Future<void> _saveDisplaySettingsToDb(
      DisplaySettings settings, String theme) async {
    if (_skipDbWrites) return;
    final current = state.valueOrNull;
    if (current == null) return;

    final payload = {
      ...settings.toDbJson(),
      'school_id': current.school.id,
      'current_theme': theme,
    };

    await _client
        .from('display_settings')
        .upsert(payload, onConflict: 'school_id');
  }

  Future<void> _saveTimelineToDb(
      ActiveTimeline timeline, String? templateId) async {
    if (_skipDbWrites) return;
    final current = state.valueOrNull;
    if (current == null) return;

    // Strip client-side placeholder IDs (e.g. 'new-{timestamp}') — only store
    // a template_id when it refers to a real DB row. Mirrors the guard in
    // _saveTemplateSettingsToDb.
    final resolvedTemplateId =
        (templateId != null && _uuidPattern.hasMatch(templateId))
            ? templateId
            : null;

    final payload = {
      'school_id': current.school.id,
      'template_id': resolvedTemplateId,
      'start_time': timeline.startTime,
      'end_time': timeline.endTime,
      'tasks_json': timeline.tasks.map((t) => t.toJson()).toList(),
      // Snapshot the resolved per-template settings + theme alongside the tasks
      // so the display, realtime peers and offline cache stay correct.
      'settings_json': current.displaySettings.toTemplateDbJson(),
      'current_theme': current.currentTheme,
      'end_card_json': timeline.endCard?.toJson(),
    };

    await _client
        .from('active_timeline')
        .upsert(payload, onConflict: 'school_id');
  }

  /// Writes only the classroom-wide columns to `display_settings`.
  Future<void> _saveGlobalDisplaySettingsToDb(DisplaySettings settings) async {
    if (_skipDbWrites) return;
    final current = state.valueOrNull;
    if (current == null) return;

    final payload = {
      'mode': settings.mode,
      'transition_type': settings.transitionType,
      'width': settings.width,
      'height': settings.height,
      'school_id': current.school.id,
    };

    await _client
        .from('display_settings')
        .upsert(payload, onConflict: 'school_id');
  }

  /// Persists a template's per-template settings + theme directly. No-op for
  /// client-side (not-yet-saved) template ids — those persist via [saveAll].
  Future<void> _saveTemplateSettingsToDb(
      String templateId, DisplaySettings settings, String? theme) async {
    if (_skipDbWrites) return;
    if (!_uuidPattern.hasMatch(templateId)) return;
    final current = state.valueOrNull;
    if (current == null) return;

    await _client
        .from('templates')
        .update({
          'settings_json': settings.toTemplateDbJson(),
          'current_theme': theme,
        })
        .eq('id', templateId)
        .eq('school_id', current.school.id);
  }

  /// Updates only the settings/theme snapshot on the existing `active_timeline`
  /// row (the tasks are untouched).
  Future<void> _saveTimelineSnapshotToDb(
      DisplaySettings settings, String theme) async {
    if (_skipDbWrites) return;
    final current = state.valueOrNull;
    if (current == null) return;

    // Update-only by school_id — the snapshot is a partial write that should
    // only apply when a timeline row already exists (it never creates one).
    await _client.from('active_timeline').update({
      'settings_json': settings.toTemplateDbJson(),
      'current_theme': theme,
    }).eq('school_id', current.school.id);
  }

  static final _uuidPattern = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');

  Future<void> _saveTimelineConfigToDb(
      ActiveTimeline timeline, String? templateId) async {
    await _saveTimelineToDb(timeline, templateId);
  }

  /// Persists all templates atomically via the save_school_templates RPC:
  /// one round trip, one transaction. Existing templates keep their IDs (so
  /// active_timeline/weekly_schedules references never churn); returns the
  /// client-id -> DB-id map for templates created this save.
  Future<Map<String, String>> _saveTemplatesToDb(
      List<TaskTemplate> allTemplates) async {
    if (_skipDbWrites) return {};
    final current = state.valueOrNull;
    if (current == null) return {};

    final res = await _client.rpc('save_school_templates', params: {
      'p_school_id': current.school.id,
      'p_templates': allTemplates
          .map((t) => {
                'id': t.id.toString(),
                'name': t.name,
                'start_time': t.startTime,
                'end_time': t.endTime,
                'settings_json': t.settings.toTemplateDbJson(),
                'current_theme': t.theme,
                'end_card_json': t.endCard?.toJson(),
                'tasks': t.tasks
                    .map((task) => {
                          'type': task.type,
                          'content': task.content,
                          'duration': task.duration,
                          'image_url': task.imageUrl,
                          'icon': task.icon,
                          'width': task.width,
                          'height': task.height,
                          'break_after': task.breakAfter,
                          'transition_scale': task.transitionScale,
                        })
                    .toList(),
              })
          .toList(),
    });

    return Map<String, String>.from(res as Map? ?? {});
  }

  Future<void> _saveWeeklyScheduleToDb(WeeklySchedule schedule) async {
    if (_skipDbWrites) return;
    final current = state.valueOrNull;
    if (current == null) return;

    final payload = {
      'school_id': current.school.id,
      ...schedule.toJson(),
    };

    await _client
        .from('weekly_schedules')
        .upsert(payload, onConflict: 'school_id');
  }

  /// Persists all custom themes atomically via the save_custom_themes RPC
  /// (upsert by id + prune, one transaction) — replaces the old
  /// delete-everything-then-reinsert loop.
  Future<void> _saveCustomThemesToDb(List<ThemeConfig> themes) async {
    if (_skipDbWrites) return;
    final current = state.valueOrNull;
    if (current == null) return;

    await _client.rpc('save_custom_themes', params: {
      'p_school_id': current.school.id,
      'p_themes': themes
          .map((theme) => {
                'id': theme.id,
                'name': theme.name,
                'card_bg': theme.cardBgColor,
                'card_border': theme.cardBorderColor,
                'card_border_width': theme.cardBorderWidth,
                'page_bg': theme.bgGradientFrom,
                'page_gradient': theme.bgGradientTo,
                'font_family': theme.fontFamily,
                'dot_completed': theme.tickPastColor,
                'dot_current': theme.tickCurrentColor,
                'dot_upcoming': theme.tickFutureColor,
                'emoji': theme.emoji,
              })
          .toList(),
    });
  }
}

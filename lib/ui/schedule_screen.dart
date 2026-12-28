import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import '../data/schedule_model.dart';
import '../data/resources.dart';
import '../data/specs.dart';
import '../domain/directory.dart';
import '../domain/models.dart';
import '../domain/schedule.dart';
import '../domain/time_utils.dart';
import 'day_chips.dart';
import 'day_pager.dart';
import 'derived.dart';
import 'group_picker.dart';
import 'icons.dart';
import 'day_feed.dart';
import 'lesson_menu.dart';
import 'motion.dart';
import 'not_found.dart';
import 'notices_page.dart';
import 'saved_list.dart' show nowLine;
import 'saved_schedules.dart';
import 'share_sheet.dart';
import 'widgets.dart' show BackBar;
import 'schedule_filter.dart';
import 'schedule_header_parts.dart';
import 'scope.dart';
import 'season_sky.dart';
import '../domain/season.dart';
import 'schedule_env.dart';
import 'theme.dart';
import 'week_month.dart';
import 'type_settings.dart';

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key, required this.controller, this.previewGroup, this.previewTeacher});
  final AppController controller;
  final String? previewGroup;
  final String? previewTeacher;

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  AppController get _c => widget.controller;
  late final ValueNotifier<DateTime> _selected = ValueNotifier(_c.clock.value.today);
  late final ValueNotifier<int> _mode = ValueNotifier(_preview ? 0 : _c.store.prefs.value.mode);
  final ValueNotifier<ScheduleModel?> _previewModel = ValueNotifier(null);
  Resource<Object?>? _previewResource;
  late DateTime _today = _c.clock.value.today;

  bool get _teacherMode => widget.previewTeacher != null || (!_preview && _c.store.prefs.value.activeTeacher.isNotEmpty);

  Listenable get _sourceListenable => Listenable.merge([_c.model, _previewModel, _c.teacherModel, _c.store.prefs]);

  ScheduleModel? _readSource() {
    if (_preview) return _previewModel.value;
    if (_teacherMode) return _c.teacherModel.value;
    return _c.model.value;
  }

  bool get _preview => widget.previewGroup != null || widget.previewTeacher != null;
  final ValueNotifier<double> _headerHeight = ValueNotifier(190);
  static final ValueNotifier<double> _still = ValueNotifier(0);
  final ValueNotifier<double> _headerShift = ValueNotifier(0);
  final ValueNotifier<double?> _dayTrack = ValueNotifier(null);
  final GlobalKey _headerKey = GlobalKey();
  ScheduleModel? _envModel;
  ScheduleEnv? _env;

  @override
  void initState() {
    super.initState();
    _selected.addListener(_resetShift);
    _mode.addListener(_onMode);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    _c.clock.addListener(_onClock);
    _feed = _c.store.prefs.value.dayFeed;
    _c.store.prefs.addListener(_onPrefs);
    if (_preview) {
      final teacher = widget.previewTeacher;
      final Resource<Object?> resource = teacher != null ? _c.hub.watch<List<SharedLesson>>(teacherScheduleSpec(teacher)) : _c.hub.watch<GroupPackage>(packageSpec(widget.previewGroup!));
      _previewResource = resource..addListener(_onPreviewPackage);
      _onPreviewPackage();
    } else {
      _c.selectedDay.addListener(_onPendingDay);
      _onPendingDay();
    }
  }

  void _onPreviewPackage() {
    final data = _previewResource?.value.data;
    if (data == null || identical(data, _previewData)) return;
    _previewData = data;
    _previewModel.value = data is GroupPackage ? _c.modelOf(data) : _c.teacherModelOf(widget.previewTeacher!, data as List<SharedLesson>);
  }

  Object? _previewData;

  bool _feed = false;

  void _onPrefs() {
    final feed = _c.store.prefs.value.dayFeed;
    if (feed == _feed) return;
    _feed = feed;
    _headerShift.value = 0;
    if (feed) _mode.value = 0;
  }

  void _onClock() {
    final today = _c.clock.value.today;
    if (sameDay(today, _today)) return;
    if (sameDay(_selected.value, _today)) _selected.value = today;
    _today = today;
  }

  void _onPendingDay() {
    final day = _c.selectedDay.value;
    if (day == null) return;
    _c.selectedDay.value = null;
    _selected.value = day;
    _mode.value = _c.store.prefs.value.mode;
  }

  @override
  void dispose() {
    _c.clock.removeListener(_onClock);
    _c.store.prefs.removeListener(_onPrefs);
    _previewResource?.removeListener(_onPreviewPackage);
    _c.selectedDay.removeListener(_onPendingDay);
    _previewModel.dispose();
    _selected.dispose();
    _mode.dispose();
    _headerHeight.dispose();
    _headerShift.dispose();
    _dayTrack.dispose();
    super.dispose();
  }

  void _resetShift() {
    if (_headerShift.value != 0) _headerShift.value = 0;
  }

  void _onMode() {
    _resetShift();
    if (!_preview) _c.store.setPrefs((p) => p.copyWith(mode: _mode.value));
  }

  void _measure() {
    final box = _headerKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    if ((box.size.height - _headerHeight.value).abs() > 0.5) _headerHeight.value = box.size.height;
  }

  ScheduleEnv _envFor(ScheduleModel model) {
    final hidden = _c.store.prefs.value.hiddenKinds.toSet();
    final marking = _own && _c.store.prefs.value.markButtons;
    if (_envModel == model && _env != null && setEquals(_env!.hiddenKinds, hidden) && _env!.marking == marking) return _env!;
    _envModel = model;
    return _env = ScheduleEnv(
      model: model,
      store: _c.store,
      clock: _c.clock,
      selected: _selected,
      headerHeight: _headerHeight,
      headerShift: _headerShift,
      openLesson: (row) => _openLesson(row.date, row.item.key),
      openCancelled: (row) => _openLesson(row.date, cancelledKey(row.lesson)),
      openDay: _openDay,
      motion: context.motionEnabled,
      dayTrack: _dayTrack,
      hiddenKinds: hidden,
      marking: marking,
      lessonMenu: _own ? _openMenu : null,
    );
  }

  void _openLesson(DateTime date, String key) {
    if (_teacherMode) {
      final lesson = _readSource()?.findLesson(date, key)?.lesson;
      final group = lesson?.stream.firstOrNull?.code;
      if (lesson == null || group == null) return;
      context.open('lesson', {'date': ymd(date), 'group': group, 'sub': '${lesson.subgroup}', 'slot': '0', 'key': key});
      return;
    }
    final group = widget.previewGroup ?? _c.store.selection.value.group;
    final sub = _preview ? 0 : _c.store.selection.value.subgroup;
    context.open('lesson', {'date': ymd(date), 'group': group, 'sub': '$sub', 'slot': '0', 'key': key});
  }

  bool get _own => !_preview && !_teacherMode;

  void _openMenu(CardRow row) {
    final sel = _c.store.selection.value;
    showLessonMenu(context, date: row.date, item: row.item, group: sel.group, subgroup: sel.subgroup);
  }

  void _openDay(DateTime day) {
    _selected.value = day;
    _mode.value = 0;
  }

  void _step(int step) {
    final d = _selected.value;
    if (_mode.value == 2) {
      final first = DateTime.utc(d.year, d.month + step, 1);
      final last = DateTime.utc(first.year, first.month + 1, 0).day;
      _selected.value = DateTime.utc(first.year, first.month, d.day < last ? d.day : last);
    } else {
      _selected.value = addDays(d, 7 * step);
    }
  }

  void _openPicker() => showGroupSheet(context, _c);

  bool _awayFromToday() {
    final now = _c.clock.value.today;
    final d = _selected.value;
    return switch (_mode.value) {
      2 => d.year != now.year || d.month != now.month,
      1 => startOfIsoWeek(d) != startOfIsoWeek(now),
      _ => !sameDay(d, now),
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Material(
      color: c.background,
      child: Stack(children: [
        Positioned.fill(child: SafeArea(
        bottom: false,
        child: Derived<ScheduleModel?>(
          listenable: _sourceListenable,
          read: _readSource,
          builder: (context, model) => switch (model) {
            null when _preview => _PreviewLoading(resource: _previewResource!),
            null when _teacherMode => const _Loading(),
            null => _NoGroup(onPick: _openPicker),
            final m when widget.previewTeacher != null && m.pkg.lessons.isEmpty && m.pkg.planned.isEmpty => _PreviewMissing(title: fullTeacherName(widget.previewTeacher!, _c.names)),
            final m => Derived<(String, bool)>(listenable: _c.store.prefs, read: () => (_c.store.prefs.value.hiddenKinds.join(','), _c.store.prefs.value.markButtons), builder: (context, _) => _content(context, m)),
          },
        ),
      )),
        Positioned(top: 0, left: 0, right: 0, height: MediaQuery.paddingOf(context).top, child: IgnorePointer(child: ColoredBox(key: const ValueKey('status-veil'), color: c.skyTop))),
      ]),
    );
  }

  Widget _content(BuildContext context, ScheduleModel model) {
    final env = _envFor(model);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    final c = context.pal;
    return Stack(
      children: [
        Positioned.fill(
          child: Derived<int>(
            listenable: _mode,
            read: () => _mode.value,
            builder: (context, mode) => AnimatedSwitcher(
              duration: context.moving(Motion.fade),
              layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [...previous, ?current]),
              child: KeyedSubtree(key: ValueKey(mode), child: switch (mode) {
              0 => Derived<(bool, bool, String, bool, bool)>(
                  listenable: _c.store.prefs,
                  read: () {
                    final p = _c.store.prefs.value;
                    return (p.hidePast, p.showCancelled, p.hiddenKinds.join(','), p.showGaps, p.dayFeed);
                  },
                  builder: (context, flags) => flags.$5
                      ? DayFeed(
                          key: ValueKey(env),
                          env: env,
                          showCancelled: flags.$2,
                          hiddenKinds: flags.$3.isEmpty ? const {} : flags.$3.split(',').toSet(),
                          showGaps: flags.$4,
                        )
                      : DayPager(
                    key: ValueKey(env),
                    env: env,
                    hidePast: flags.$1,
                    showCancelled: flags.$2,
                    hiddenKinds: flags.$3.isEmpty ? const {} : flags.$3.split(',').toSet(),
                    showGaps: flags.$4,
                  ),
                ),
              _ => PeriodPager(key: ValueKey((env, mode)), env: env, month: mode == 2),
            }),
            ),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ValueListenableBuilder<double>(
            valueListenable: _headerShift,
            builder: (context, shift, child) => Transform.translate(offset: Offset(0, -shift), child: child),
            child: NotificationListener<SizeChangedLayoutNotification>(
              onNotification: (_) {
                WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
                return true;
              },
              child: SizeChangedLayoutNotifier(
                child: Container(
                  key: _headerKey,
                  color: c.background,
                  child: c.season == Season.none
                      ? _header(context, model)
                      : Stack(children: [
                          Positioned.fill(child: SeasonSky(shift: _still, depth: 150)),
                          Padding(padding: EdgeInsets.only(top: garlandSpace(context)), child: _header(context, model)),
                        ]),
                ),
              ),
            ),
          ),
        ),
        _todayPop(c),
      ],
    );
  }

  Widget _header(BuildContext context, ScheduleModel model) {
    final c = context.pal;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _titleRow(context, c),
        _infoRow(context, c, model),
        if (_preview && (widget.previewTeacher != null || widget.previewGroup != _c.store.selection.value.group)) _previewNotice(context, c),
        _controlsRow(context),
        Derived<bool>(
          listenable: _mode,
          read: () => _mode.value == 0,
          builder: (context, day) => day ? DayChips(env: _env!) : const SizedBox.shrink(),
        ),
        const SizedBox(height: 6),
      ],
    );
  }

  Widget _titleRow(BuildContext context, Pal c) {
    Widget action(String label, String icon, VoidCallback onTap) => Tap(label: label, onTap: onTap, child: SizedBox(width: 44, height: 44, child: Center(child: AppIcon(icon, size: 22, color: c.text))));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 5, 0),
      child: Row(
        children: [
          Expanded(
            child: Derived<DateTime>(
              listenable: _selected,
              read: () => _selected.value,
              builder: (context, d) => FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: '${d.day} ', style: T.title.copyWith(color: c.text)),
                    TextSpan(text: monthsGenitive[d.month - 1].cased, style: T.title.copyWith(color: c.link)),
                  ]),
                  maxLines: 1,
                  softWrap: false,
                ),
              ),
            ),
          ),
          if (_preview) ...[
            _starAction(c),
            action('Поделиться', 'share', () => showShareSheet(context, model: _readSource()!, day: _selected.value)),
            action('Закрыть', 'close', () => Navigator.of(context).maybePop()),
          ] else ...[
            action('Поиск', 'search', () => context.open('search')),
            const NoticeBell(),
            action('Что показывать', 'filter', () => showScheduleFilter(context, _c)),
          ],
        ],
      ),
    );
  }

  Widget _starAction(Pal c) => Derived<bool>(
        listenable: _c.store.prefs,
        read: () => widget.previewTeacher != null ? _c.store.prefs.value.savedTeachers.contains(widget.previewTeacher) : _c.store.prefs.value.savedGroups.contains(widget.previewGroup),
        builder: (context, saved) => Tap(
          label: saved ? 'Убрать из сохранённых' : 'Сохранить расписание',
          onTap: () => widget.previewTeacher != null ? toggleSavedTeacher(_c, widget.previewTeacher!) : toggleSavedGroup(_c, widget.previewGroup!),
          child: SizedBox(width: 44, height: 44, child: Center(child: AppIcon('star', size: 22, color: saved ? c.link : c.muted))),
        ),
      );

  Widget _infoRow(BuildContext context, Pal c, ScheduleModel model) {
    final style = T.caption.copyWith(height: 16 / 13, color: c.muted);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Derived<(String, String, String)>(
        listenable: Listenable.merge([_selected, _mode, _c.clock, _c.store.selection, _c.store.prefs]),
        read: () {
          final d = _selected.value;
          final week = weekTypeFor(d, model.pkg.semesterStart) == 'UPPER' ? 'верхняя' : 'нижняя';
          final sel = _c.store.selection.value;
          final teacher = widget.previewTeacher ?? (_teacherMode ? _c.store.prefs.value.activeTeacher : '');
          final group = teacher.isNotEmpty ? teacher : widget.previewGroup != null ? widget.previewGroup! : '${sel.group}${sel.subgroup > 0 ? ' · ${sel.subgroup} п/г' : ''}';
          return ('${dayNames[isoDay(d)]} · $week неделя', '${dayShort[isoDay(d)]} · $week', group);
        },
        builder: (context, info) => LayoutBuilder(
          builder: (context, box) {
            final (full, short, group) = info;
            final scaler = MediaQuery.textScalerOf(context);
            double measure(String text, TextStyle style) {
              final painter = TextPainter(text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)), textDirection: TextDirection.ltr, textScaler: scaler, maxLines: 1)..layout();
              return painter.width;
            }

            final groupWidth = measure(group, style.copyWith(fontWeight: FontWeight.w500)) + 16 + 16 + 2 + 2;
            final fits = measure(full, style) + 8 + groupWidth <= box.maxWidth;
            return Row(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: box.maxWidth * 0.62),
                  child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(fits ? full : short, maxLines: 1, softWrap: false, style: style)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(child: _groupButton(c, style, group)),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _todayPop(Pal c) => Positioned(
        right: 16,
        bottom: 16 + MediaQuery.paddingOf(context).bottom,
        child: Derived<bool>(
          listenable: Listenable.merge([_selected, _mode, _c.clock]),
          read: _awayFromToday,
          builder: (context, away) => AnimatedSwitcher(
            duration: context.moving(Motion.move),
            switchInCurve: Motion.enter,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(position: Tween(begin: const Offset(0, 0.6), end: Offset.zero).animate(animation), child: child),
            ),
            child: away ? KeyedSubtree(key: const ValueKey('today'), child: _todayPill(c)) : const SizedBox.shrink(key: ValueKey('none')),
          ),
        ),
      );

  Widget _todayPill(Pal c) => Tap(
        label: 'Вернуться к сегодняшнему дню',
        onTap: () => _selected.value = _c.clock.value.today,
        child: Container(
          height: 44,
          padding: const EdgeInsets.fromLTRB(14, 0, 18, 0),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: c.hairline),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: c.dark ? 0.45 : 0.14), blurRadius: 14, offset: const Offset(0, 4))],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            AppIcon('schedule', size: 18, color: c.link),
            const SizedBox(width: 8),
            Text('Сегодня'.cased, maxLines: 1, softWrap: false, style: T.subject.copyWith(color: c.text)),
          ]),
        ),
      );

  Widget _groupButton(Pal c, TextStyle style, String group) {
    final label = style.copyWith(fontWeight: FontWeight.w500, color: c.text);
    final box = Container(
      height: 28,
      padding: EdgeInsets.only(left: 8, right: _preview ? 8 : 4),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: c.hairline)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(child: group.length <= 18 ? FittedBox(fit: BoxFit.scaleDown, child: Text(group, maxLines: 1, softWrap: false, style: label)) : Text(group, maxLines: 1, overflow: TextOverflow.ellipsis, style: label)),
        if (!_preview) ...[
          const SizedBox(width: 2),
          AppIcon('chevronDown', size: 16, color: c.muted),
        ],
      ]),
    );
    if (_preview) return box;
    return Tap(label: 'Расписание', onTap: _openPicker, child: HitHeight(child: box));
  }

  Widget _previewNotice(BuildContext context, Pal c) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
          decoration: surfaceDecoration(c, 14),
          child: Row(
            children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.previewTeacher != null ? fullTeacherName(widget.previewTeacher!, _c.names) : 'Чужая группа · ваша ${_c.store.selection.value.group}'.cased, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.caption.copyWith(color: c.muted)),
                  if (widget.previewTeacher != null) _teacherPlace(c),
                ]),
              ),
              const SizedBox(width: 8),
              Tap(
                label: widget.previewTeacher != null ? 'Сделать это расписание моим' : 'Сделать ${widget.previewGroup} моей группой',
                onTap: () async {
                  final teacher = widget.previewTeacher;
                  if (teacher != null) {
                    _c.store.setPrefs((p) => p.copyWith(activeTeacher: teacher, lastTeacher: teacher));
                    context.openTab(1);
                    return;
                  }
                  try {
                    await _c.chooseGroup(widget.previewGroup!, subgroup: 0);
                  } catch (_) {
                    return;
                  }
                  if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
                },
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8), child: Text(widget.previewTeacher != null ? 'Сделать моим' : 'Сделать моей'.cased, style: T.captionSemi.copyWith(color: c.link))),
              ),
            ],
          ),
        ),
      );

  Widget _teacherPlace(Pal c) => Derived<String?>(
        listenable: Listenable.merge([_previewModel, _c.clock]),
        read: () {
          final model = _previewModel.value;
          final now = _c.clock.value;
          return model == null ? null : nowLine(model, now.today, now.minute);
        },
        builder: (context, place) => place == null ? const SizedBox.shrink() : Text(place, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.captionSemi.copyWith(color: c.text)),
      );

  Widget _controlsRow(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 4, 2),
      child: LayoutBuilder(
        builder: (context, box) => SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Derived<int>(
                listenable: _mode,
                read: () => _mode.value,
                builder: (context, m) => ModeSwitch(value: m, onChanged: (i) => _mode.value = i, compact: box.maxWidth < 360),
              ),
              PeriodNav(selected: _selected, mode: _mode, onStep: _step, arrowWidth: box.maxWidth < 320 ? 44 : (box.maxWidth < 360 ? 32 : 36)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => Center(child: Text('Загружаем расписание'.cased, style: T.body.copyWith(color: context.pal.muted)));
}

class _PreviewMissing extends StatelessWidget {
  const _PreviewMissing({this.title = ''});
  final String title;

  @override
  Widget build(BuildContext context) => Column(children: [
        BackBar(title: title),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: NothingFound(icon: 'schedule', hint: '')),
      ]);
}

class _PreviewLoading extends StatelessWidget {
  const _PreviewLoading({required this.resource});
  final Resource<Object?> resource;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: resource,
        builder: (context, state, _) => state.error != null && !state.loading ? const _PreviewMissing() : const Column(children: [BackBar(title: ''), Expanded(child: _Loading())]),
      );
}

class _NoGroup extends StatelessWidget {
  const _NoGroup({required this.onPick});
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Выберите группу, чтобы увидеть расписание'.cased, style: T.body.copyWith(color: c.text)),
          const SizedBox(height: 12),
          Tap(onTap: onPick, child: Text('Выбрать группу'.cased, style: T.bodyLink.copyWith(color: c.link))),
        ],
      ),
    );
  }
}

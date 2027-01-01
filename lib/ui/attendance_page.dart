import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_controller.dart';
import '../domain/attendance.dart';
import '../domain/grades.dart' show normalText;
import '../domain/official.dart';
import '../domain/schedule.dart';
import '../domain/subject_card.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'derived.dart';
import 'icons.dart';
import 'motion.dart';
import 'scope.dart';
import 'settings_group.dart';
import 'sheet.dart';
import 'theme.dart';
import 'widgets.dart';

List<PastLesson> pastOf(AppController app) {
  final model = app.model.value;
  if (model == null) return const [];
  final now = app.clock.value;
  return pastLessons(items: model.items, semesterStart: model.pkg.semesterStart, today: now.today, minute: now.minute);
}

MissesSummary missesOf(AppController app) =>
    missesSummary(past: pastOf(app), semesterStart: app.model.value?.pkg.semesterStart, marks: app.store.marks.value, cards: app.store.subjects.value);

List<PastLesson> unmarkedOf(AppController app) {
  final known = {for (final m in app.store.marks.value) m.id};
  return [for (final p in pastOf(app)) if (!known.contains('${ymd(p.date)}|${p.lesson.key}')) p];
}

String missesLabel(int count) => '$count ${plural(count, 'пропуск', 'пропуска', 'пропусков')}';

void markLesson(AppController app, DateTime date, DayLesson lesson, Visit visit) {
  HapticFeedback.selectionClick();
  app.store.setMarks([LessonMark.of(date, lesson, visit)]);
}

Future<void> showMarkSheet(BuildContext context, {required DateTime date, required DayLesson lesson}) {
  final app = context.app;
  return showAppSheet<void>(
    context,
    title: 'Посещение',
    subtitle: '${lesson.lesson.subject} · ${formatDayDate(date)}',
    builder: (ctx) => ValueListenableBuilder(
      valueListenable: app.store.marks,
      builder: (ctx, _, _) {
        final mark = app.store.markOf(date, lesson.key);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final v in Visit.values)
              SheetChip(
                label: visitLabel[v]!,
                selected: mark?.visit == v,
                onTap: () {
                  markLesson(app, date, lesson, v);
                  if (v != Visit.absent) Navigator.of(ctx).pop();
                },
              ),
            if (mark != null)
              SheetChip(
                label: 'Убрать отметку',
                selected: false,
                onTap: () {
                  app.store.removeMarks({mark.id});
                  Navigator.of(ctx).pop();
                },
              ),
          ]),
          if (mark?.visit == Visit.absent) ...[
            const SheetLabel('Причина'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final r in AbsenceReason.values) SheetChip(label: absenceLabel[r]!, selected: mark!.reason == r, onTap: () => app.store.setMarks([mark.copyWith(reason: r)])),
            ]),
          ],
        ]);
      },
    ),
  );
}

class MarkRow extends StatelessWidget {
  const MarkRow({super.key, required this.app, required this.date, required this.lesson, this.padding = EdgeInsets.zero, this.raised = false});
  final bool raised;
  final AppController app;
  final DateTime date;
  final DayLesson lesson;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    if (!countsAttendance(lesson)) return const SizedBox.shrink();
    return Derived<(bool, LessonMark?)>(
      listenable: Listenable.merge([app.clock, app.store.marks]),
      read: () => (lessonStarted(date, lesson, app.clock.value.today, app.clock.value.minute), app.store.markOf(date, lesson.key)),
      builder: (context, state) {
        final (started, mark) = state;
        final c = context.pal;
        if (!started) return const SizedBox.shrink();
        if (mark != null) {
          final absent = mark.visit == Visit.absent;
          final label = absent && mark.reason != AbsenceReason.noReason ? 'Не был · ${absenceLabel[mark.reason]!.toLowerCase()}' : visitLabel[mark.visit]!;
          return Align(
            alignment: Alignment.centerLeft,
            child: Tap(
              label: 'Отметка: $label',
              onTap: () => showMarkSheet(context, date: date, lesson: lesson),
              child: Padding(
                padding: padding + const EdgeInsets.symmetric(vertical: 8),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  AppIcon(absent ? 'close' : (mark.visit == Visit.present ? 'check' : 'minus'), size: 14, color: absent ? c.danger : (mark.visit == Visit.present ? c.link : c.muted)),
                  const SizedBox(width: 6),
                  Flexible(child: Text(label, style: T.microSemi.copyWith(color: absent ? c.danger : c.muted))),
                ]),
              ),
            ),
          );
        }
        Widget pill(Visit visit) => Tap(
              label: '${visitLabel[visit]}, ${lesson.lesson.subject}',
              onTap: () => markLesson(app, date, lesson, visit),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 36, minWidth: 72),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(color: raised ? c.surface : c.soft, borderRadius: rounded(12)),
                  child: Text(visitLabel[visit]!, textAlign: TextAlign.center, style: T.captionSemi.copyWith(color: c.text)),
                ),
              ),
            );
        return Padding(
          padding: padding,
          child: Wrap(spacing: 8, children: [pill(Visit.present), pill(Visit.absent)]),
        );
      },
    );
  }
}

class MarkAllButton extends StatelessWidget {
  const MarkAllButton({super.key, required this.app, required this.date, required this.items});
  final AppController app;
  final DateTime date;
  final List<DayLesson> items;

  List<DayLesson> _open() {
    final now = app.clock.value;
    return [for (final it in countedLessons(items)) if (lessonStarted(date, it, now.today, now.minute) && app.store.markOf(date, it.key) == null) it];
  }

  @override
  Widget build(BuildContext context) => Derived<int>(
        listenable: Listenable.merge([app.clock, app.store.marks]),
        read: () => _open().length,
        builder: (context, count) => count < 2
            ? const SizedBox.shrink()
            : PrimaryButton(
                label: 'Был на всех',
                secondary: true,
                onTap: () {
                  HapticFeedback.selectionClick();
                  app.store.setMarks([for (final it in _open()) LessonMark.of(date, it, Visit.present)]);
                },
              ),
      );
}

Future<void> showMissesSheet(BuildContext context, String subject) {
  final app = context.app;
  return showAppSheet<void>(
    context,
    title: 'Пропуски',
    subtitle: subject,
    builder: (ctx) => ListenableBuilder(
      listenable: Listenable.merge([app.store.marks, app.store.subjects]),
      builder: (ctx, _) {
        final card = cardOf(app.store.subjects.value, subject);
        final marked = app.store.marks.value.where((m) => m.subject == subject && m.visit == Visit.absent).length;
        return SheetGroup(children: [
          StepperRow(title: 'Добавить вручную', value: card.extraMisses, onChanged: (v) => app.store.setSubject(subject, (s) => s.copyWith(extraMisses: v))),
          StepperRow(title: 'Мой лимит', value: card.missLimit, empty: 'Нет', onChanged: (v) => app.store.setSubject(subject, (s) => s.copyWith(missLimit: v))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: LiveNumber(value: marked + card.extraMisses, format: (v) => 'Всего ${missesLabel(v.round())}', style: T.subject.copyWith(color: ctx.pal.text)),
          ),
        ]);
      },
    ),
  );
}

class StepperRow extends StatelessWidget {
  const StepperRow({super.key, required this.title, required this.value, required this.onChanged, this.empty = '0'});
  final String title;
  final int value;
  final ValueChanged<int> onChanged;
  final String empty;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    Widget button(String icon, String label, int next, bool enabled) => Tap(
          label: '$title: $label',
          onTap: enabled ? () => onChanged(next) : () {},
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: c.background, borderRadius: rounded(10)),
                alignment: Alignment.center,
                child: AppIcon(icon, size: 18, color: enabled ? c.text : c.axis),
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      child: Row(children: [
        Expanded(child: Text(title, style: T.subject.copyWith(color: c.text))),
        button('minus', 'меньше', value - 1, value > 0),
        ConstrainedBox(constraints: const BoxConstraints(minWidth: 32), child: Text(value == 0 ? empty : '$value', textAlign: TextAlign.center, style: T.subject.copyWith(color: c.text))),
        button('plus', 'больше', value + 1, true),
      ]),
    );
  }
}

List<LessonMark> unmarkedPasses(AppController app, PassJournal journal) {
  final out = <String, LessonMark>{};
  final past = pastOf(app);
  for (final p in journal.items) {
    if (p.late) continue;
    final pairs = [
      for (final x in past)
        if (ymd(x.date) == p.date && normalText(x.lesson.lesson.subject) == normalText(p.subject) && passTypeLabel(p.type) == kindLabel[x.lesson.lesson.kind]) x,
    ];
    if (pairs.length > (p.hours / 2).ceil()) continue;
    for (final x in pairs) {
      if (app.store.markOf(x.date, x.lesson.key)?.visit == Visit.absent) continue;
      final mark = LessonMark.of(x.date, x.lesson, Visit.absent).copyWith(reason: p.value.toUpperCase().startsWith('Б') ? AbsenceReason.sick : p.excused ? AbsenceReason.excused : AbsenceReason.noReason);
      out[mark.id] = mark;
    }
  }
  return out.values.toList();
}

class AttendancePage extends StatefulWidget {
  const AttendancePage({super.key});

  @override
  State<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<AttendancePage> {
  bool _asked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    if (context.app.session.value != null) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? context.app.auth.passes.refresh() : null);
  }

  void _takeJournal(BuildContext context, List<LessonMark> marks) {
    final store = context.app.store;
    final before = [for (final m in marks) ?store.marks.value.where((x) => x.id == m.id).firstOrNull];
    store.setMarks(marks);
    showToast(context, 'Перенесено: ${marks.length}', action: 'Вернуть', onAction: () {
      store.removeMarks({for (final m in marks) m.id});
      store.setMarks(before);
    });
  }

  Future<void> _markAll(BuildContext context, List<PastLesson> open) async {
    final app = context.app;
    if (!await confirm(context, title: 'Отметить ${pluralLessons(open.length)} как «был»?', ok: 'Отметить')) return;
    final marks = [for (final p in open) LessonMark.of(p.date, p.lesson, Visit.present)];
    app.store.setMarks(marks);
    if (context.mounted) showToast(context, 'Отмечено', action: 'Вернуть', onAction: () => app.store.removeMarks({for (final m in marks) m.id}));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ListenableBuilder(
      listenable: Listenable.merge([app.model, app.store.marks, app.store.subjects, app.store.prefs, app.clock, app.session, app.auth.passes]),
      builder: (context, _) {
        final c = context.pal;
        final summary = missesOf(app);
        final open = unmarkedOf(app).reversed.toList();
        final journal = app.session.value == null ? null : app.auth.passes.value.data;
        final missing = journal == null ? const <LessonMark>[] : unmarkedPasses(app, journal);
        final missed = [for (final m in app.store.marks.value) if (m.visit == Visit.absent) m]..sort((a, b) => b.date.compareTo(a.date));
        return PageScaffold(
          title: 'Мои пропуски',
          children: [
            if (app.model.value == null)
              EmptyBox(icon: 'people', title: 'Группа не выбрана', actionLabel: 'Выбрать группу', onAction: () => context.open('groups'))
            else ...[
              SurfaceCard(
                padding: const EdgeInsets.all(20),
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('${summary.total}', style: T.display.copyWith(color: c.text)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        [
                          plural(summary.total, 'пропуск', 'пропуска', 'пропусков'),
                          if (summary.marked > 0) 'был на ${(summary.present * 100 / summary.marked).round()} % отмеченных',
                        ].join('\n'),
                        style: T.caption.copyWith(color: c.muted),
                      ),
                    ),
                  ),
                ]),
              ),
              if (journal != null) ...[
                SectionLabel('В журнале · ${hoursLabel(journal.hours)}${(journal.excusedHours ?? 0) > 0 && journal.plainHours != null ? ', без причины ${journal.plainHours}' : ''}'),
                SettingsGroup(top: 0, children: [
                  if (journal.items.isEmpty) const SettingsRow(title: 'Пропусков нет'),
                  for (final p in journal.items.take(20))
                    SettingsRow(
                      title: shownSubject(app.store.subjects.value, p.subject),
                      detail: [if (parseYmd(p.date) case final day?) formatDayDate(day), passTypeLabel(p.type).toLowerCase(), if (p.label != 'Пропуск') p.label.toLowerCase()].join(' · '),
                      trailing: Text('${p.hours} ч', style: T.subject.copyWith(color: p.late || p.excused ? c.muted : c.text)),
                    ),
                ]),
                if (missing.isNotEmpty) ...[
                  const VGap(8),
                  PrimaryButton(label: 'Перенести в мои пропуски', secondary: true, onTap: () => _takeJournal(context, missing)),
                ],
              ],
              if (summary.subjects.isNotEmpty) ...[
                const SectionLabel('Предметы'),
                SettingsGroup(top: 0, children: [
                  for (final s in summary.subjects)
                    SettingsRow(
                      title: shownSubject(app.store.subjects.value, s.subject),
                      detail: [
                        if (s.present > 0) 'был ${s.present}',
                        if (s.unmarked > 0) 'не отмечено ${s.unmarked}',
                        if (s.left != null) s.overLimit ? 'лимит ${s.limit} превышен' : 'до лимита ${s.left}',
                      ].join(' · '),
                      trailing: Text('${s.total}', style: T.heading.copyWith(color: s.overLimit ? c.danger : (s.total == 0 ? c.muted : c.text))),
                      onTap: () => showMissesSheet(context, s.subject),
                    ),
                ]),
              ],
              if (missed.isNotEmpty) ...[
                const SectionLabel('Пропущено'),
                SettingsGroup(top: 0, children: [
                  for (final m in missed)
                    SettingsRow(
                      title: m.subject,
                      detail: [parseYmd(m.date) == null ? m.date : formatDayDate(parseYmd(m.date)!), kindLabel[m.kind] ?? '', absenceLabel[m.reason]!.toLowerCase()].join(' · '),
                      trailing: Tap(label: 'Убрать пропуск', onTap: () => app.store.removeMarks({m.id}), child: Padding(padding: const EdgeInsets.all(8), child: Text('Убрать', style: T.captionSemi.copyWith(color: c.link)))),
                    ),
                ]),
              ],
              if (open.isNotEmpty) ...[
                SectionLabel('Не отмечено · ${open.length}'),
                SettingsGroup(top: 0, children: [
                  for (final p in open.take(20))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p.lesson.lesson.subject, style: T.subject.copyWith(color: c.text)),
                        Text('${dayShort[isoDay(p.date)]}, ${formatDayDate(p.date)}, ${shortTime(p.lesson.bell.start)} · ${kindLabel[p.lesson.lesson.kind]}', style: T.micro.copyWith(color: c.muted)),
                        MarkRow(app: app, date: p.date, lesson: p.lesson),
                      ]),
                    ),
                ]),
                const VGap(8),
                PrimaryButton(label: 'Был на всех неотмеченных', secondary: true, onTap: () => _markAll(context, open)),
              ],
              const VGap(8),
              SettingsGroup(children: [
                SettingsToggle(title: 'Кнопки «Был» и «Не был» в расписании', value: app.store.prefs.value.markButtons, onChanged: (v) => app.store.setPrefs((p) => p.copyWith(markButtons: v))),
                if (app.native.available)
                  SettingsToggle(
                    title: 'Напоминать отметить пары',
                    value: app.store.prefs.value.markAlerts,
                    onChanged: (v) {
                      app.store.setPrefs((p) => p.copyWith(markAlerts: v));
                      if (v) app.native.requestNotifications();
                    },
                  ),
              ]),
            ],
          ],
        );
      },
    );
  }
}

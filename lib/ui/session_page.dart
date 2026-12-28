import 'package:flutter/material.dart';

import '../data/schedule_model.dart';
import '../data/session_items.dart';
import '../domain/deadline.dart';
import '../domain/exam_topics.dart';
import '../domain/models.dart';
import '../domain/schedule.dart';
import '../domain/schedule_share.dart';
import '../domain/study_log.dart';
import '../domain/study_tools.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'derived.dart';
import 'focus_page.dart';
import 'icons.dart';
import 'lesson_card.dart';
import 'lesson_route.dart';
import 'motion.dart';
import 'own_lessons_page.dart';
import 'scope.dart';
import 'settings_group.dart';
import 'share_sheet.dart';
import 'sheet.dart';
import 'theme.dart';
import 'ticket_import.dart';
import 'tickets_page.dart';
import 'type_settings.dart';
import 'widgets.dart';

String daysLeftLabel(DateTime today, DateTime date) => switch (daysBetween(today, date)) {
      0 => 'Сегодня',
      1 => 'Завтра',
      < 0 => 'Прошёл',
      final n => 'Через $n ${plural(n, 'день', 'дня', 'дней')}',
    };

String sessionWhen(SessionItem x) => '${dayShort[isoDay(x.date)]}, ${formatDayDate(x.date)}, ${shortTime(x.lesson.bell.start)}';

ScheduleModel? sourceModel(BuildContext context) {
  final app = context.app;
  return app.store.prefs.value.activeTeacher.isNotEmpty ? app.teacherModel.value : app.model.value;
}

void openPreparation(BuildContext context, SessionItem x) {
  if (x.lesson.lesson.kind == 'consultation' || context.app.store.prefs.value.activeTeacher.isNotEmpty) {
    openSessionItem(context, x);
  } else {
    context.open('exam', {'subject': x.lesson.lesson.subject});
  }
}

void openSessionItem(BuildContext context, SessionItem x) {
  final sel = context.app.store.selection.value;
  final teacher = context.app.store.prefs.value.activeTeacher.isNotEmpty;
  final group = teacher ? (x.lesson.lesson.stream.firstOrNull?.code ?? sel.group) : sel.group;
  openLesson(context, date: x.date, group: group, subgroup: teacher ? 0 : sel.subgroup, key: x.lesson.key, slot: 0);
}

class SessionPage extends StatelessWidget {
  const SessionPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ListenableBuilder(
      listenable: Listenable.merge([app.model, app.teacherModel, app.store.prefs, app.store.topics, app.store.results, app.clock]),
      builder: (context, _) {
        final model = sourceModel(context);
        final now = app.clock.value;
        final all = model == null ? const <SessionItem>[] : sessionItems(model);
        final ahead = model == null ? const <SessionItem>[] : upcomingSession(model, now.today, now.minute);
        final graded = [for (final x in ahead) if (x.lesson.lesson.kind != 'consultation') x];
        List<SessionItem> of(String kind) => [for (final x in ahead) if (x.lesson.lesson.kind == kind) x];
        final passed = [for (final x in all) if (x.lesson.lesson.kind != 'consultation' && !ahead.contains(x)) x];
        return PageScaffold(
          title: 'Сессия',
          actions: [
            Tap(
              label: 'Добавить зачёт или экзамен',
              onTap: () => showOwnLessonSheet(context, kind: 'exam'),
              child: SizedBox(width: 48, height: 56, child: Center(child: AppIcon('plus', size: 22, color: context.pal.text))),
            ),
            if (all.isNotEmpty)
              Tap(
                label: 'Поделиться сессией',
                onTap: () => showShareSheet(context, model: model!, day: now.today, period: SharePeriod.session),
                child: SizedBox(width: 56, height: 56, child: Center(child: AppIcon('share', size: 22, color: context.pal.text))),
              ),
          ],
          children: [
            if (model == null)
              EmptyBox(icon: 'people', title: 'Группа не выбрана', actionLabel: 'Выбрать группу', onAction: () => context.open('groups'))
            else if (all.isEmpty)
              _PeriodHero(model: model, today: now.today)
            else ...[
              if (graded.isNotEmpty) SessionHero(item: graded.first, today: now.today, study: true) else const EmptyBox(icon: 'session', title: 'Сессия позади'),
              for (final kind in const ['credit', 'exam'])
                if (of(kind).isNotEmpty) ...[
                  SectionLabel(kind == 'credit' ? 'Зачёты' : 'Экзамены'),
                  for (final x in of(kind)) Padding(padding: const EdgeInsets.only(bottom: 8), child: _ExamCard(item: x, all: all, today: now.today, past: false)),
                ],
              if (passed.isNotEmpty) ...[
                const SectionLabel('Прошли'),
                for (final x in passed) Padding(padding: const EdgeInsets.only(bottom: 8), child: _ExamCard(item: x, all: all, today: now.today, past: true)),
              ],
            ],
            const VGap(8),
            RowsCard(children: [
              MenuRow(icon: 'result', title: 'Итог сессии', onTap: () => context.open('results')),
              MenuRow(icon: 'chart', title: 'Мой семестр', onTap: () => context.open('recap')),
              MenuRow(icon: 'bell', title: 'Напоминать накануне', trailing: const ExamAlertSwitch(), onTap: () => toggleExamAlerts(context)),
              MenuRow(icon: 'gradebook', title: 'Зачётная книжка', onTap: () => context.open('gradebook')),
              MenuRow(icon: 'academic', title: 'Праздники и график', onTap: () => context.open('academic')),
              MenuRow(icon: 'knowledge', title: 'Предметы по курсам', onTap: () => context.open('plan')),
            ]),
          ],
        );
      },
    );
  }
}

class _PeriodHero extends StatelessWidget {
  const _PeriodHero({required this.model, required this.today});
  final ScheduleModel model;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final status = sessionStatus(model.pkg.calendar, today);
    return switch (status) {
      SessionAhead() => _CountBox(label: 'До сессии', days: status.days, note: _range(status.period)),
      SessionRunning() => _CountBox(label: 'Осталось до конца сессии', days: status.daysLeft, note: _range(status.period)),
      SessionOver() => const EmptyBox(icon: 'session', title: 'Сессия позади'),
      SessionNone() => const EmptyBox(icon: 'session', title: 'Даты сессии не опубликованы'),
    };
  }

  String _range(Period p) => '${formatDayDate(parseYmd(p.from)!)} – ${formatDayDate(parseYmd(p.to)!)}';
}

class _CountBox extends StatelessWidget {
  const _CountBox({required this.label, required this.days, required this.note});
  final String label;
  final int days;
  final String note;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return SurfaceCard(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: T.captionSemi.copyWith(color: c.muted)),
        Text(pluralDays(days), style: T.display.copyWith(color: c.text)),
        Text(note, style: T.caption.copyWith(color: c.muted)),
      ]),
    );
  }
}

void toggleExamAlerts(BuildContext context) {
  final app = context.app;
  final on = !app.store.prefs.value.examAlerts;
  app.store.setPrefs((p) => p.copyWith(examAlerts: on));
  if (on) app.native.requestNotifications();
}

class ExamAlertSwitch extends StatelessWidget {
  const ExamAlertSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final prefs = context.app.store.prefs;
    return Derived<bool>(listenable: prefs, read: () => prefs.value.examAlerts, builder: (context, on) => SwitchPill(value: on));
  }
}

class SessionHero extends StatelessWidget {
  const SessionHero({super.key, required this.item, required this.today, this.study = false});
  final SessionItem item;
  final DateTime today;
  final bool study;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final lesson = item.lesson.lesson;
    final teacher = teachersLabel(lesson, context.app.names);
    final topics = topicsOf(context.app.store.topics.value, lesson.subject);
    return SurfaceCard(
      padding: const EdgeInsets.all(20),
      onTap: () => openPreparation(context, item),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(daysLeftLabel(today, item.date), style: T.display.copyWith(fontSize: 34, height: 40 / 34, color: c.text)),
        const SizedBox(height: 10),
        Text(lesson.subject, style: T.heading.copyWith(color: c.text)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          KindChip(kind: lesson.kind, solid: true),
          Text(sessionWhen(item), style: T.caption.copyWith(color: c.muted)),
          if (roomsLabel(lesson) != noRoomLabel) Text('ауд. ${roomsLabel(lesson)}', style: T.caption.copyWith(color: c.muted)),
        ]),
        if (teacher.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(teacher, style: T.caption.copyWith(color: c.muted))),
        if (study) ...[
          if (topics.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 14), child: ReadinessBar(topics: topics)),
          const SizedBox(height: 14),
          PrimaryButton(label: topics.isEmpty ? 'Добавить билеты' : 'Повторить билеты', onTap: () => context.open(topics.isEmpty ? 'exam' : 'cards', {'subject': lesson.subject})),
        ],
      ]),
    );
  }
}

class _ExamCard extends StatelessWidget {
  const _ExamCard({required this.item, required this.all, required this.today, required this.past});
  final SessionItem item;
  final List<SessionItem> all;
  final DateTime today;
  final bool past;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final app = context.app;
    final lesson = item.lesson.lesson;
    final topics = topicsOf(app.store.topics.value, lesson.subject);
    final help = all.where((x) => x.lesson.lesson.kind == 'consultation' && x.lesson.lesson.subject == lesson.subject && !x.date.isAfter(item.date)).firstOrNull;
    return Opacity(
      opacity: past ? 0.5 : 1,
      child: SurfaceCard(
        padding: const EdgeInsets.all(16),
        onTap: () => context.open('exam', {'subject': lesson.subject}),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(lesson.subject, style: T.subject.copyWith(color: c.text)),
          const SizedBox(height: 4),
          Text([sessionWhen(item), if (roomsLabel(lesson) != noRoomLabel) 'ауд. ${roomsLabel(lesson)}'].join(' · '), style: T.caption.copyWith(color: c.text)),
          if (help != null) Text('Консультация ${sessionWhen(help)} · ауд. ${roomsLabel(help.lesson.lesson)}', style: T.caption.copyWith(color: c.muted)),
          Text(teachersLabel(lesson, app.names), style: T.caption.copyWith(color: c.muted)),
          if (topics.isNotEmpty && !past) Padding(padding: const EdgeInsets.only(top: 10), child: ReadinessBar(topics: topics)),
        ]),
      ),
    );
  }
}

class ReadinessBar extends StatelessWidget {
  const ReadinessBar({super.key, required this.topics});
  final List<ExamTopic> topics;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final value = readiness(topics);
    return Row(children: [
      Expanded(
        child: LiveBar(value: value / 100, color: c.link, track: c.track),
      ),
      const SizedBox(width: 10),
      LiveNumber(value: value, format: (v) => '${v.round()} %', style: T.captionSemi.copyWith(color: c.text)),
    ]);
  }
}

class ExamPage extends StatefulWidget {
  const ExamPage({super.key, required this.subject});
  final String subject;

  @override
  State<ExamPage> createState() => _ExamPageState();
}

class _ExamPageState extends State<ExamPage> {
  Future<void> _add() => showTicketImport(context, subject: widget.subject);

  void _toggle(ExamTopic topic) {
    final app = context.app;
    saveTopic(app, topic.done ? topic.toggled() : topic.rated(true, app.clock.value.today));
  }

  void _dropAsked(AskedQuestion item) {
    final store = context.app.store;
    final before = store.asked.value;
    store.setAsked([for (final x in before) if (x.id != item.id) x]);
    showToast(context, 'Вопрос удалён', action: 'Вернуть', onAction: () => store.setAsked([...store.asked.value, item]));
  }

  Future<void> _addAsked() async {
    final app = context.app;
    final text = await askText(context, title: 'Что спросили', hint: 'Вопрос с экзамена', ok: 'Добавить');
    if (text != null) app.store.addAsked(widget.subject, text, app.clock.value.today);
  }

  Future<void> _clear() async {
    final store = context.app.store;
    if (await confirm(context, title: 'Удалить все билеты предмета?')) store.setTopics([for (final t in store.topics.value) if (t.subject != widget.subject) t]);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.pal;
    return ListenableBuilder(
      listenable: Listenable.merge([app.model, app.teacherModel, app.store.topics, app.store.asked, app.store.deadlines, app.clock]),
      builder: (context, _) {
        final today = app.clock.value.today;
        final model = sourceModel(context);
        final events = model == null ? const <SessionItem>[] : [for (final x in sessionItems(model)) if (x.lesson.lesson.subject == widget.subject) x];
        final target = events.where((x) => x.lesson.lesson.kind != 'consultation').lastOrNull;
        final topics = topicsOf(app.store.topics.value, widget.subject);
        final hard = topics.where((t) => t.state == TicketState.hard).length;
        final asked = askedFor(app.store.asked.value, widget.subject);
        final busy = [
          if (model != null && target != null)
            for (final x in sessionItems(model))
              if (x.lesson.lesson.kind != 'consultation' && !x.date.isBefore(today) && x.date.isBefore(target.date) && topicsOf(app.store.topics.value, x.lesson.lesson.subject).any((t) => !t.done)) x.date,
        ];
        final plan = target == null ? const <PlanDay>[] : studyPlan(topics, planStart(today, target.date, busy), target.date);
        return PageScaffold(
          title: 'Подготовка',
          actions: [
            if (topics.isNotEmpty)
              Tap(
                label: 'Поделиться билетами',
                onTap: () => app.sharing.text(topicsText(widget.subject, topics)),
                child: SizedBox(width: 48, height: 56, child: Center(child: AppIcon('share', size: 22, color: c.text))),
              ),
            Tap(label: 'Добавить билеты', onTap: _add, child: SizedBox(width: 48, height: 56, child: Center(child: AppIcon('plus', size: 22, color: c.text)))),
          ],
          children: [
            Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 10), child: Text(widget.subject, style: T.lessonTitle.copyWith(color: c.text))),
            if (events.isNotEmpty)
              SettingsGroup(top: 0, children: [
                for (final x in events)
                  SettingsRow(
                    title: kindLabel[x.lesson.lesson.kind]!,
                    detail: [sessionWhen(x), if (roomsLabel(x.lesson.lesson) != noRoomLabel) 'ауд. ${roomsLabel(x.lesson.lesson)}'].join(' · '),
                    trailing: Text(daysLeftLabel(today, x.date), style: T.caption.copyWith(color: c.muted)),
                    onTap: () => openSessionItem(context, x),
                  ),
                StudyTimeRow(subject: widget.subject),
              ])
            else
              SettingsGroup(top: 0, children: [StudyTimeRow(subject: widget.subject)]),
            const SectionLabel('Билеты'),
            if (topics.isEmpty)
              EmptyBox(icon: 'checklist', title: 'Билетов пока нет', actionLabel: 'Добавить билеты', onAction: _add)
            else ...[
              SurfaceCard(
                padding: EdgeInsets.fromLTRB(16, 16, 16, hard > 0 ? 4 : 16),
                child: Column(children: [
                  ReadinessBar(topics: topics),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(child: PrimaryButton(label: 'Повторить', onTap: () => context.open('cards', {'subject': widget.subject}))),
                    const SizedBox(width: 8),
                    Expanded(child: PrimaryButton(label: 'Пробный экзамен', secondary: true, onTap: () => context.open('mock', {'subject': widget.subject}))),
                  ]),
                  if (hard > 0)
                    Tap(
                      label: 'Повторить только «Не знаю», $hard',
                      onTap: () => context.open('cards', {'subject': widget.subject, 'only': 'hard'}),
                      child: SizedBox(height: 44, child: Center(child: Text('Только «Не знаю» · $hard', style: T.captionSemi.copyWith(color: c.link)))),
                    ),
                ]),
              ),
              const VGap(8),
              SurfaceCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [for (final t in topics) TopicRow(key: ValueKey(t.id), topic: t, onCheck: () => _toggle(t))]),
              ),
              if (plan.isNotEmpty) ...[
                const SectionLabel('План по дням'),
                SettingsGroup(top: 0, children: [
                  for (final day in plan)
                    SettingsRow(
                      title: sameDay(day.date, today) ? 'Сегодня' : humanDate(ymd(day.date)),
                      detail: day.topics.map((t) => t.title).join('; '),
                      trailing: Text(formatDuration(day.topics.length * topicMinutes), style: T.caption.copyWith(color: c.muted)),
                    ),
                ]),
              ],
            ],
            const SectionLabel('Что спросили'),
            SettingsGroup(top: 0, children: [
              for (final a in asked)
                SettingsRow(
                  title: a.text,
                  trailing: Tap(label: 'Удалить вопрос', onTap: () => _dropAsked(a), child: SizedBox(width: 48, height: 48, child: Center(child: AppIcon('close', size: 16, color: c.muted)))),
                ),
              SettingsRow(icon: 'plus', title: 'Добавить вопрос', onTap: _addAsked),
              if (asked.isNotEmpty) SettingsRow(icon: 'share', title: 'Поделиться', onTap: () => app.sharing.text(askedText(widget.subject, asked))),
            ]),
            if (openDeadlinesFor(app.store.deadlines.value, widget.subject) case final list when list.isNotEmpty) ...[
              const SectionLabel('Дедлайны'),
              SettingsGroup(top: 0, children: [for (final d in list) SettingsRow(title: d.title, detail: deadlineWhen(d, today, app.clock.value.minute), onTap: () => context.open('deadlines'))]),
            ],
            if (topics.isNotEmpty) ...[const VGap(16), PrimaryButton(label: 'Удалить все билеты', secondary: true, onTap: _clear)],
          ],
        );
      },
    );
  }
}

List<Deadline> openDeadlinesFor(List<Deadline> all, String subject) => [for (final d in all) if (!d.done && d.subject == subject) d]..sort(deadlineOrder);

class CheckMark extends StatelessWidget {
  const CheckMark({super.key, required this.done});
  final bool done;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return CheckDraw(done: done, fill: c.link, ink: c.onLink, ring: c.axis);
  }
}

Future<String?> askText(BuildContext context, {required String title, required String hint, String initial = '', String ok = 'Сохранить'}) => showAppSheet<String>(context, title: title, builder: (_) => _AskText(hint: hint, initial: initial, ok: ok));

class _AskText extends StatefulWidget {
  const _AskText({required this.hint, required this.initial, required this.ok});
  final String hint;
  final String initial;
  final String ok;

  @override
  State<_AskText> createState() => _AskTextState();
}

class _AskTextState extends State<_AskText> {
  late final TextEditingController _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        SheetField(controller: _text, hint: widget.hint, lines: 6, autofocus: true, onChanged: () => setState(() {})),
        const SizedBox(height: 16),
        SheetButton(label: widget.ok, enabled: _text.text.trim().isNotEmpty, onTap: () => Navigator.of(context).pop(_text.text)),
      ]);
}

class SheetField extends StatelessWidget {
  const SheetField({super.key, required this.controller, required this.hint, this.lines = 1, this.autofocus = false, this.onChanged, this.onSubmitted});
  final TextEditingController controller;
  final String hint;
  final int lines;
  final bool autofocus;
  final VoidCallback? onChanged;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return TextField(
      controller: controller,
      autofocus: autofocus,
      minLines: 1,
      maxLines: lines,
      textCapitalization: TextCapitalization.sentences,
      onChanged: (_) => onChanged?.call(),
      onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
      style: T.body.copyWith(color: c.text),
      cursorColor: c.link,
      decoration: InputDecoration(
        hintText: hint.cased,
        hintStyle: T.body.copyWith(color: c.muted),
        filled: true,
        fillColor: c.surface,
        contentPadding: const EdgeInsets.all(14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      ),
    );
  }
}

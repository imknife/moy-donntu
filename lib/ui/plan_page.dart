import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import '../data/session_items.dart';
import '../domain/directory.dart';
import '../domain/study_plan.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'derived.dart';
import 'icons.dart';
import 'lesson_card.dart' show KindChip;
import 'scope.dart';
import 'settings_group.dart';
import 'sheet.dart';
import 'theme.dart';
import 'type_settings.dart';
import 'widgets.dart';

String _count(num value) => value == value.roundToDouble() ? '${value.round()}' : '$value'.replaceFirst('.', ',');

String planHours(PlanSubject s) => [
      if (s.lectures > 0) 'лекции ${_count(s.lectures)}',
      if (s.labs > 0) 'лабораторные ${_count(s.labs)}',
      if (s.practices > 0) 'практика ${_count(s.practices)}',
    ].join(' · ');

class PlanPage extends StatefulWidget {
  const PlanPage({super.key, this.group = ''});
  final String group;

  @override
  State<PlanPage> createState() => _PlanPageState();
}

class _PlanPageState extends State<PlanPage> {
  late String _group = widget.group;
  int? _course;
  Future<PlanData>? _data;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _data ??= context.app.planData();
  }

  Future<void> _pick(PlanBook book, String current) async {
    final codes = book.codes;
    final own = planCode(context.app.store.selection.value.group);
    if (codes.remove(own)) codes.insert(0, own);
    final picked = await showChoiceSheet(context, title: 'Учебный план', options: codes, selected: codes.indexOf(current), details: [for (final c in codes) c == own ? 'Моя группа' : '']);
    if (picked == null || !mounted) return;
    setState(() {
      _group = codes[picked] == own ? '' : codes[picked];
      _course = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ListenableBuilder(
      listenable: Listenable.merge([app.store.selection, app.model, app.clock]),
      builder: (context, _) {
        final own = app.store.selection.value.group;
        final group = _group.isEmpty ? own : _group;
        return FutureBuilder<PlanData>(
          future: _data,
          builder: (context, snapshot) {
            final data = snapshot.data;
            final plan = data?.book.of(group);
            return PageScaffold(title: 'Предметы по курсам', children: [
              if (data == null && !snapshot.hasError)
                const Padding(padding: EdgeInsets.only(top: 8), child: SkeletonBox(height: 220))
              else if (data != null && group.isEmpty) ...[
                EmptyBox(icon: 'people', title: 'Группа не выбрана', actionLabel: 'Выбрать группу', onAction: () => context.open('groups')),
                const VGap(8),
                PillButton(label: 'Открыть план другой группы', onTap: () => _pick(data.book, '')),
              ] else if (plan == null)
                const EmptyBox(icon: 'academic', title: 'Учебного плана нет')
              else
                ..._content(context, data!, plan, group, own),
            ]);
          },
        );
      },
    );
  }

  List<Widget> _content(BuildContext context, PlanData data, StudyPlan plan, String group, String own) {
    final app = context.app;
    final today = app.clock.value.today;
    final now = semesterOf(group, today);
    final course = _course ?? ((now + 1) ~/ 2).clamp(1, plan.courses);
    final mine = planCode(group) == planCode(own);
    final model = app.model.value;
    final dates = <String, String>{
      if (mine && model != null)
        for (final x in sessionItems(model))
          if (x.lesson.lesson.kind != 'consultation') '${x.lesson.lesson.kind}|${subjectKey(x.lesson.lesson.subject)}': formatDayDate(x.date),
    };
    return [
      Row(children: [
        SelectorPill(label: 'Учебный план', value: plan.code == planCode(group) ? plan.code : '${planCode(group)}, план ${plan.code}', onTap: () => _pick(data.book, plan.code)),
      ]),
      const VGap(8),
      SegmentedPill(options: [for (var i = 1; i <= plan.courses; i++) '$i курс'], value: course - 1, height: 36, onChanged: (i) => setState(() => _course = i + 1)),
      for (final semester in [course * 2 - 1, course * 2])
        if (plan.semester(semester) case final subjects when subjects.isNotEmpty) ...[
          _SemesterHead(number: semester, now: now, totals: planTotals(subjects)),
          SettingsGroup(top: 0, children: [
            for (final s in subjects)
              _SubjectRow(
                subject: s,
                teachers: teachersFor(data.teachers, s.name, mine ? own : group),
                current: semester == now,
                date: semester == now ? dates['${s.exam ? 'exam' : 'credit'}|${subjectKey(s.name)}'] : null,
                onTap: () => showPlanSheet(context, data: data, plan: plan, subject: s, group: mine ? own : group, current: semester == now),
              ),
          ]),
        ],
    ];
  }
}

class _SemesterHead extends StatelessWidget {
  const _SemesterHead({required this.number, required this.now, required this.totals});
  final int number;
  final int now;
  final PlanTotals totals;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final mark = number == now ? 'сейчас' : (number == now + 1 ? 'следующий' : (number < now ? 'пройден' : ''));
    final parts = [
      if (totals.exams > 0) '${totals.exams} ${plural(totals.exams, 'экзамен', 'экзамена', 'экзаменов')}',
      if (totals.credits > 0) '${totals.credits} ${plural(totals.credits, 'зачёт', 'зачёта', 'зачётов')}',
      if (totals.papers > 0) '${totals.papers} ${plural(totals.papers, 'курсовая', 'курсовые', 'курсовых')}',
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('$number семестр', style: T.heading.copyWith(color: c.text)),
          if (mark.isNotEmpty) Text(mark, style: T.captionMedium.copyWith(color: number == now ? c.link : c.muted)),
        ]),
        if (parts.isNotEmpty) Text(parts.join(', '), style: T.caption.copyWith(color: c.muted)),
      ]),
    );
  }
}

class _SubjectRow extends StatelessWidget {
  const _SubjectRow({required this.subject, required this.teachers, required this.current, required this.date, required this.onTap});
  final PlanSubject subject;
  final TeachersNow teachers;
  final bool current;
  final String? date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final s = subject;
    final extra = [
      ?date,
      if (s.marks.contains('g')) 'с оценкой',
      if (s.project) 'курсовой проект',
      if (s.coursework) 'курсовая работа',
      if (s.practice) 'практика',
      if (s.optional) 'по желанию',
      if (s.choice) 'на выбор',
    ];
    final people = teachers.names.take(2).join(', ');
    return Tap(
      label: s.name,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.name, style: T.subject.copyWith(color: c.text)),
              if (s.exam || s.credit || extra.isNotEmpty) ...[
                const SizedBox(height: 4),
                Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  if (s.exam || s.credit) KindChip(kind: s.exam ? 'exam' : 'credit'),
                  if (extra.isNotEmpty) Text(extra.join(' · '), style: T.caption.copyWith(color: c.muted)),
                ]),
              ],
              if (people.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(teachers.source.isEmpty ? people : '$people, сейчас у ${teachers.source}', style: T.caption.copyWith(color: c.muted)),
              ],
            ]),
          ),
          const SizedBox(width: 8),
          AppIcon('chevron', size: 16, color: c.muted),
        ]),
      ),
    );
  }
}

Future<void> showPlanSheet(BuildContext context, {required PlanData data, required StudyPlan plan, required PlanSubject subject, required String group, required bool current}) {
  final app = context.app;
  final people = teachersFor(data.teachers, subject.name, group);
  final own = app.ownSubjects.where((x) => subjectKey(x) == subjectKey(subject.name)).firstOrNull;
  final others = [for (final s in plan.every(subject.name)) if (s.semester != subject.semester) s];
  final department = data.book.departments[subject.department];
  return showAppSheet<void>(
    context,
    title: subject.name,
    subtitle: '${(subject.semester + 1) ~/ 2} курс, ${subject.semester} семестр',
    builder: (ctx) {
      void go(String route, Map<String, String> params) {
        Navigator.of(ctx).pop();
        context.open(route, params);
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SheetGroup(children: [
          if (subject.control.isNotEmpty) PlanFact('Контроль', subject.control.join(', ')),
          if (planHours(subject).isNotEmpty) PlanFact('Занятия, часов', planHours(subject)),
          PlanFact('Всего', '${_count(subject.hours)} ${plural(subject.hours.round(), 'час', 'часа', 'часов')}${subject.units > 0 ? ', ${_count(subject.units)} з.е.' : ''}'),
          if (department != null) PlanFact('Кафедра', department),
          for (final s in others) PlanFact('${s.semester} семестр', s.control.isEmpty ? '${_count(s.hours)} ч' : s.control.join(', ')),
        ]),
        if (people.names.isNotEmpty)
          SheetGroup(label: people.source.isEmpty ? (current ? 'Преподаватели' : 'Преподаватели сейчас') : 'Сейчас ведёт у ${people.source}', children: [
            for (final name in people.names) SheetRow(title: fullTeacherName(name, app.names), onTap: () => go('teacher', {'name': name})),
          ]),
        if (own != null) ...[const VGap(12), SheetButton(label: 'Открыть предмет', onTap: () => go('subject', {'name': own}))],
      ]);
    },
  );
}

class PlanFact extends StatelessWidget {
  const PlanFact(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label.cased, style: T.micro.copyWith(color: c.muted)),
        Text(value, style: T.subject.copyWith(color: c.text)),
      ]),
    );
  }
}

class SubjectPlanBlock extends StatefulWidget {
  const SubjectPlanBlock({super.key, required this.subject});
  final String subject;

  @override
  State<SubjectPlanBlock> createState() => _SubjectPlanBlockState();
}

class _SubjectPlanBlockState extends State<SubjectPlanBlock> {
  Future<PlanData>? _data;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _data ??= context.app.planData();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<PlanData>(
        future: _data,
        builder: (context, snapshot) {
          final app = context.app;
          final data = snapshot.data;
          final group = app.store.selection.value.group;
          final plan = data?.book.of(group);
          final list = plan?.every(widget.subject) ?? const <PlanSubject>[];
          if (data == null || plan == null || list.isEmpty) return const SizedBox.shrink();
          final now = semesterOf(group, app.clock.value.today);
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SectionLabel('По учебному плану'),
            SettingsGroup(top: 0, children: [
              for (final s in list)
                SettingsRow(
                  title: '${s.semester} семестр${s.semester == now ? ', сейчас' : ''}',
                  detail: [...s.control, '${_count(s.hours)} ч'].join(' · '),
                  onTap: () => showPlanSheet(context, data: data, plan: plan, subject: s, group: group, current: s.semester == now),
                ),
            ]),
          ]);
        },
      );
}

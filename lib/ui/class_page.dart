import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_controller.dart';
import '../domain/attendance.dart';
import '../domain/journal.dart';
import '../domain/study_plan.dart';
import '../domain/time_utils.dart';
import 'attendance_page.dart' show StepperRow;
import 'common.dart';
import 'derived.dart';
import 'icons.dart';
import 'roster_page.dart';
import 'scope.dart';
import 'session_page.dart' show SheetField;
import 'sheet.dart';
import 'theme.dart';
import 'type_settings.dart';
import 'widgets.dart';

const double _labCell = 48;

class ClassPage extends StatefulWidget {
  const ClassPage({super.key, required this.subject, required this.group, this.tab = 0, this.day = ''});
  final String subject;
  final String group;
  final int tab;
  final String day;

  @override
  State<ClassPage> createState() => _ClassPageState();
}

class _ClassPageState extends State<ClassPage> {
  late int _tab = widget.tab.clamp(0, 2);
  late String _day = widget.day;
  int _subgroup = 0;
  bool _planExam = false;
  bool _planAsked = false;
  bool _photo = false;
  int _shot = 0;
  final _head = ScrollController();
  final _body = ScrollController();

  @override
  void initState() {
    super.initState();
    _body.addListener(() {
      if (_head.hasClients) _head.jumpTo(_body.offset.clamp(0, _head.position.maxScrollExtent));
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_planAsked) return;
    _planAsked = true;
    final today = context.app.clock.value.today;
    context.app.planData().then((data) {
      final found = data.book.of(widget.group)?.find(widget.subject, semesterOf(widget.group, today));
      if (mounted && (found?.exam ?? false)) setState(() => _planExam = true);
    }, onError: (Object _) {});
  }

  @override
  void dispose() {
    _head.dispose();
    _body.dispose();
    super.dispose();
  }

  AppController get _app => context.app;

  void _change(ClassLog Function(ClassLog log) change) {
    HapticFeedback.selectionClick();
    _app.store.setClass(widget.subject, widget.group, change);
  }

  List<String> _days(ClassLog log, DateTime today) {
    final out = <String>{...log.visits.keys, if (_day.isNotEmpty) _day};
    final model = _app.store.prefs.value.activeTeacher.isEmpty ? null : _app.teacherModel.value;
    final start = parseYmd(model?.pkg.semesterStart ?? '');
    if (model != null && start != null) {
      final key = subjectKey(widget.subject);
      for (var day = start; !day.isAfter(today); day = addDays(day, 1)) {
        for (final it in model.items(day)) {
          if (attendanceKinds.contains(it.lesson.kind) && subjectKey(it.lesson.subject) == key && it.lesson.stream.any((g) => g.code == widget.group)) out.add('${ymd(day)}#${it.num}');
        }
      }
    }
    if (out.isEmpty) out.add('${ymd(today)}#0');
    return out.toList()..sort((a, b) => b.compareTo(a));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final app = context.app;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([app.store.journal, app.teacherModel, app.clock]),
          builder: (context, _) {
            final journal = app.store.journal.value;
            final log = journal.of(widget.subject, widget.group);
            final all = journal.roster(widget.group);
            final split = all.any((s) => s.subgroup != 0);
            final students = _subgroup == 0 || !split ? all : [for (final s in all) if (s.subgroup == _subgroup || s.subgroup == 0) s];
            final exam = log.exam ?? _planExam;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              BackBar(title: widget.group, actions: [
                Tap(label: 'Фото листка', onTap: () => log.photos.isEmpty ? _addPhoto() : setState(() => _photo = !_photo), child: SizedBox(width: 48, height: 56, child: Center(child: AppIcon('camera', size: 22, color: _photo && log.photos.isNotEmpty ? c.link : c.text)))),
                Tap(label: 'Действия', onTap: () => _menu(log, all, exam), child: SizedBox(width: 56, height: 56, child: Center(child: AppIcon('more', size: 22, color: c.text)))),
              ]),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Text(widget.subject, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.body.copyWith(color: c.muted)),
              ),
              if (_photo && log.photos.isNotEmpty) _photoPanel(log),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: SegmentedPill(options: const ['Лабы', 'Посещения', 'Итог'], value: _tab, height: 38, onChanged: (v) => setState(() => _tab = v))),
              if (split)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Wrap(spacing: 8, children: [for (var i = 0; i < 3; i++) SheetChip(label: i == 0 ? 'Все' : '$i подгруппа', selected: _subgroup == i, onTap: () => setState(() => _subgroup = i))]),
                ),
              const SizedBox(height: 10),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
                  clipBehavior: Clip.antiAlias,
                  child: all.isEmpty
                      ? _Blank(title: 'Добавьте студентов', action: 'Добавить студентов', onAction: () => showRosterImport(context, widget.group))
                      : switch (_tab) {
                          0 => log.labs == 0 ? _Blank(title: 'Лабораторных пока нет', action: 'Указать количество', onAction: _settings) : _labs(log, students),
                          1 => _visits(log, students, _days(log, app.clock.value.today)),
                          _ => _finals(log, students, exam),
                        },
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }

  Future<void> _addPhoto() async {
    final picked = await showChoiceSheet(context, title: 'Фото листка', options: const ['Сфотографировать', 'Выбрать из галереи'], selected: -1);
    if (picked == null || !mounted) return;
    final app = _app;
    String? path;
    try {
      path = await app.files.photo(camera: picked == 0, keep: app.store.photoPaths);
    } catch (_) {
      if (mounted) showToast(context, 'Не удалось открыть ${picked == 0 ? 'камеру' : 'фото'}');
      return;
    }
    if (path == null || !mounted) return;
    app.store.setClass(widget.subject, widget.group, (l) => l.copyWith(photos: [path!, ...l.photos]));
    setState(() {
      _photo = true;
      _shot = 0;
    });
  }

  Future<void> _removePhoto(String path) async {
    if (!await confirm(context, title: 'Удалить фото?') || !mounted) return;
    final app = _app;
    app.store.setClass(widget.subject, widget.group, (l) => l.copyWith(photos: [for (final p in l.photos) if (p != path) p]));
    setState(() => _shot = 0);
    await app.files.delete(path);
  }

  Widget _photoPanel(ClassLog log) {
    final c = context.pal;
    final index = _shot.clamp(0, log.photos.length - 1);
    final path = log.photos[index];
    Widget button(String icon, String label, VoidCallback run) => Tap(
          label: label,
          onTap: run,
          child: Container(width: 44, height: 44, alignment: Alignment.center, decoration: BoxDecoration(color: c.surface.withValues(alpha: 0.92), shape: BoxShape.circle), child: AppIcon(icon, size: 20, color: c.text)),
        );
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.34,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: c.track, borderRadius: rounded(16)),
      child: Stack(fit: StackFit.expand, children: [
        InteractiveViewer(
          key: ValueKey(path),
          maxScale: 8,
          child: Image.file(File(path), fit: BoxFit.contain, cacheWidth: 2200, errorBuilder: (_, _, _) => Center(child: Text('Фото не найдено', style: T.caption.copyWith(color: c.muted)))),
        ),
        Positioned(
          right: 8,
          bottom: 8,
          child: Row(children: [
            if (log.photos.length > 1) ...[button('swap', 'Другое фото', () => setState(() => _shot = (index + 1) % log.photos.length)), const SizedBox(width: 8)],
            button('plus', 'Добавить фото', _addPhoto),
            const SizedBox(width: 8),
            button('trash', 'Удалить фото', () => _removePhoto(path)),
          ]),
        ),
      ]),
    );
  }

  double _rowHeight(BuildContext context) => max(48, scaled(context, 40));

  Widget _name(Student s, double width, double height, {String? detail}) {
    final c = context.pal;
    return Tap(
      label: s.name,
      onTap: () => _student(s),
      child: SizedBox(
        width: width,
        height: height,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 8),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(shortStudent(s.name), maxLines: 1, style: T.subject.copyWith(color: c.text))),
            if (detail != null) Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.micro.copyWith(color: c.muted)),
          ]),
        ),
      ),
    );
  }

  Widget _labs(ClassLog log, List<Student> students) {
    final c = context.pal;
    final height = _rowHeight(context);
    final cell = max(_labCell, scaled(context, 34));
    return LayoutBuilder(builder: (context, box) {
      final width = max(box.maxWidth * 0.36, min(box.maxWidth - cell * log.labs - 12, box.maxWidth * 0.52));
      Widget strip(ScrollController controller, ScrollPhysics? physics, Widget child) => SingleChildScrollView(controller: controller, physics: physics, scrollDirection: Axis.horizontal, padding: const EdgeInsets.only(right: 12), child: child);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          height: height + 6,
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.hairline))),
          child: Row(children: [
            SizedBox(width: width),
            Expanded(
              child: strip(
                _head,
                const NeverScrollableScrollPhysics(),
                Row(children: [
                  for (var n = 1; n <= log.labs; n++)
                    Tap(
                      label: 'Лабораторная $n, сдали ${log.doneBy(n, students)} из ${students.length}',
                      onTap: () => _column(log, students, n),
                      child: SizedBox(
                        width: cell,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Text('$n', style: T.subject.copyWith(color: c.text)),
                            Text('${log.doneBy(n, students)}/${students.length}', style: T.micro.copyWith(color: c.muted)),
                          ])),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
          ]),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(top: 4, bottom: 24 + MediaQuery.paddingOf(context).bottom),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Column(children: [for (final s in students) _name(s, width, height)]),
              Expanded(
                child: strip(
                  _body,
                  null,
                  Column(children: [
                    for (final s in students)
                      Row(children: [for (var n = 1; n <= log.labs; n++) _LabCell(name: s.name, number: n, state: log.lab(s.id, n), width: cell, height: height, onTap: () => _lab(log, s, n), onHold: () => _pickLab(log, [s], n, s.name))]),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ]);
    });
  }

  void _lab(ClassLog log, Student s, int n) {
    if (log.lab(s.id, n) != null) {
      _pickLab(log, [s], n, s.name);
    } else {
      _change((l) => l.withLab([s.id], n, labAccepted));
    }
  }

  Future<void> _pickLab(ClassLog log, List<Student> students, int n, String subtitle) => showAppSheet<void>(
        context,
        title: 'Лабораторная $n',
        subtitle: subtitle,
        builder: (ctx) {
          final now = log.lab(students.first.id, n);
          return SheetGroup(children: [
            for (final state in labStates) _option(ctx, labLabel[state]!, now == state, () => _change((l) => l.withLab([students.first.id], n, state))),
            _option(ctx, 'Не сдана', now == null, () => _change((l) => l.withLab([students.first.id], n, null))),
          ]);
        },
      );

  Widget _option(BuildContext ctx, String title, bool selected, VoidCallback run) => SheetRow(
        title: title,
        trailing: selected ? AppIcon('check', size: 20, color: ctx.pal.link) : const SizedBox(width: 20),
        onTap: () {
          Navigator.of(ctx).pop();
          run();
        },
      );

  Future<void> _column(ClassLog log, List<Student> students, int n) {
    final open = [for (final s in students) if (log.lab(s.id, n) == null) s];
    return showAppSheet<void>(
      context,
      title: 'Лабораторная $n',
      subtitle: 'Сдали ${log.doneBy(n, students)} из ${students.length}',
      builder: (ctx) => SheetGroup(children: [
        if (open.isNotEmpty) _option(ctx, 'Принять у остальных: ${open.length}', false, () => _bulk('Принято: ${open.length}', (l) => l.withLab([for (final s in open) s.id], n, labAccepted))),
        if (open.length < students.length) _option(ctx, 'Снять отметки у всех', false, () => _bulk('Отметки сняты', (l) => l.withLab([for (final s in students) s.id], n, null))),
        _option(ctx, 'Отправить список долгов', false, () => _app.sharing.text(_labDebtors(log, students, n))),
      ]),
    );
  }

  String _labDebtors(ClassLog log, List<Student> students, int n) {
    final open = [for (final s in students) if (!labDone(log.lab(s.id, n))) shortStudent(s.name)];
    return ['${widget.subject}, ${widget.group}', open.isEmpty ? 'Лабораторную $n сдали все' : 'Не сдали лабораторную $n:', ...open].join('\n');
  }

  void _bulk(String text, ClassLog Function(ClassLog log) change) {
    final before = _app.store.journal.value;
    _change(change);
    showToast(context, text, action: 'Вернуть', onAction: () => _app.store.setJournal((_) => before));
  }

  Widget _visits(ClassLog log, List<Student> students, List<String> days) {
    final c = context.pal;
    final day = days.contains(_day) ? _day : days.first;
    final checked = log.checked(day);
    final marks = log.visits[day] ?? const {};
    final here = students.where((s) => marks[s.id] == null || marks[s.id] == visitLate).length;
    final height = _rowHeight(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: max(60, scaled(context, 34) + 26),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          itemCount: days.length,
          separatorBuilder: (_, _) => const SizedBox(width: 6),
          itemBuilder: (context, i) {
            final d = days[i];
            final on = d == day;
            return Tap(
              label: _dayLabel(d),
              onTap: () => setState(() => _day = d),
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(color: on ? c.segmentOn : c.background, borderRadius: rounded(14)),
                child: Text(_dayLabel(d), style: T.captionSemi.copyWith(color: on ? c.segmentOnText : (log.checked(d) ? c.text : c.muted))),
              ),
            );
          },
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
        child: Row(children: [
          Expanded(child: Text(checked ? 'Были $here из ${students.length}' : 'Не отмечено', style: T.captionSemi.copyWith(color: checked ? c.text : c.muted))),
          Tap(
            label: checked ? 'Сбросить' : 'Все были',
            onTap: () => checked ? _bulk('Отметки сброшены', (l) => l.withoutCheck(day)) : _change((l) => l.withCheck(day)),
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13), child: Text(checked ? 'Сбросить' : 'Все были', style: T.captionSemi.copyWith(color: c.link))),
          ),
        ]),
      ),
      Expanded(
        child: ListView(
          padding: EdgeInsets.only(bottom: 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            for (final s in students)
              Tap(
                label: '${s.name}, ${seatLabel[marks[s.id]] ?? (checked ? 'Был' : 'Не отмечено')}',
                onTap: () => _change((l) => l.withVisit(day, s.id, _nextVisit(marks[s.id]))),
                child: SizedBox(
                  height: height,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(children: [
                      Expanded(child: Text(shortStudent(s.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: T.subject.copyWith(color: c.text))),
                      const SizedBox(width: 8),
                      Text(
                        switch (marks[s.id]) { visitAbsent => 'Не был', visitLate => 'Опоздал', visitExcused => 'Уваж.', _ => checked ? 'Был' : '' },
                        style: T.captionSemi.copyWith(color: switch (marks[s.id]) { visitAbsent => c.danger, visitLate || visitExcused => c.text, _ => c.muted }),
                      ),
                    ]),
                  ),
                ),
              ),
          ],
        ),
      ),
    ]);
  }

  String? _nextVisit(String? now) => switch (now) { null => visitAbsent, visitAbsent => visitLate, visitLate => visitExcused, _ => null };

  String _dayLabel(String key) {
    final date = parseYmd(key.split('#').first);
    return date == null ? key : '${dayShort[isoDay(date)]} ${date.day} ${monthsGenitive[date.month - 1].substring(0, 3)}';
  }

  Widget _finals(ClassLog log, List<Student> students, bool exam) {
    final c = context.pal;
    final open = [for (final s in students) if (log.finals[s.id] == null && log.admitted(s.id)) s];
    final height = max(60.0, scaled(context, 52));
    final stats = classStats(log, students);
    return ListView(
      padding: EdgeInsets.only(bottom: 24 + MediaQuery.paddingOf(context).bottom),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 8, 0),
          child: Row(children: [
            Expanded(child: Text('Допущены ${stats.admitted} из ${stats.students}', style: T.captionSemi.copyWith(color: c.text))),
            Tap(
              label: exam ? 'Экзамен' : 'Зачёт',
              onTap: _settings,
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13), child: Text(exam ? 'Экзамен' : 'Зачёт', style: T.captionSemi.copyWith(color: c.link))),
            ),
          ]),
        ),
        for (final s in students)
          Row(children: [
            Expanded(child: LayoutBuilder(builder: (context, box) => _name(s, box.maxWidth, height, detail: _progress(log, s)))),
            Tap(
              label: '${s.name}, итог: ${finalLabel[log.finals[s.id]] ?? 'нет'}',
              onTap: () => _pickFinal(log, s, exam),
              child: Container(
                constraints: BoxConstraints(minHeight: height, minWidth: 112),
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20, left: 8),
                child: Text(
                  finalLabel[log.finals[s.id]] ?? (log.admitted(s.id) ? 'Выставить' : 'Нет допуска'),
                  style: T.captionSemi.copyWith(color: log.finals[s.id] == null ? (log.admitted(s.id) ? c.link : c.muted) : (finalPassed(log.finals[s.id]) ? c.text : c.danger)),
                ),
              ),
            ),
          ]),
        if (!exam && open.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(20, 16, 20, 0), child: PrimaryButton(label: 'Зачесть допущенным: ${open.length}', onTap: () => _bulk('Зачтено: ${open.length}', (l) => l.withFinal([for (final s in open) s.id], finalCredit)))),
      ],
    );
  }

  String _progress(ClassLog log, Student s) => [
        if (log.labs > 0) 'Лабы ${log.labsDone(s.id)} из ${log.labs}',
        if (log.missed(s.id) > 0) '${log.labs > 0 ? 'пропусков' : 'Пропусков'} ${log.missed(s.id)}',
        if (log.labs == 0 && log.missed(s.id) == 0) log.visits.isEmpty ? 'Отметок нет' : 'Без пропусков',
      ].join(' · ');

  Future<void> _pickFinal(ClassLog log, Student s, bool exam) => showAppSheet<void>(
        context,
        title: exam ? 'Экзамен' : 'Зачёт',
        subtitle: s.name,
        builder: (ctx) => SheetGroup(children: [
          for (final v in exam ? const ['5', '4', '3', '2', finalAbsent] : const [finalCredit, finalFail, finalAbsent]) _option(ctx, finalLabel[v]!, log.finals[s.id] == v, () => _change((l) => l.withFinal([s.id], v))),
          if (log.finals[s.id] != null) _option(ctx, 'Убрать итог', false, () => _change((l) => l.withFinal([s.id], null))),
        ]),
      );

  Future<void> _student(Student s) => showAppSheet<void>(
        context,
        title: s.name,
        subtitle: widget.group,
        builder: (_) => _StudentSheet(app: _app, subject: widget.subject, group: widget.group, student: s),
      );

  Future<void> _settings() => showAppSheet<void>(
        context,
        title: 'Предмет',
        subtitle: widget.subject,
        builder: (ctx) => ValueListenableBuilder<Journal>(
          valueListenable: _app.store.journal,
          builder: (ctx, journal, _) {
            final log = journal.of(widget.subject, widget.group);
            return Column(children: [
              SheetGroup(children: [StepperRow(title: 'Лабораторных', value: log.labs, onChanged: (v) => _change((l) => l.copyWith(labs: v)))]),
              const SizedBox(height: 12),
              SegmentedPill(options: const ['Зачёт', 'Экзамен'], value: (log.exam ?? _planExam) ? 1 : 0, height: 38, onChanged: (v) => _change((l) => l.copyWith(exam: v == 1))),
            ]);
          },
        ),
      );

  Future<void> _menu(ClassLog log, List<Student> students, bool exam) => showAppSheet<void>(
        context,
        title: widget.group,
        subtitle: widget.subject,
        builder: (ctx) {
          Widget row(String title, VoidCallback run) => SheetRow(
                title: title,
                onTap: () {
                  Navigator.of(ctx).pop();
                  run();
                },
              );
          return SheetGroup(children: [
            row('Лабораторные и вид контроля', _settings),
            row('Список студентов', () => context.open('roster', {'group': widget.group})),
            if (students.isNotEmpty) ...[
              if (log.labs > 0) row('Отправить должников', () => _app.sharing.text(debtorsText(log, students))),
              row('Отправить итоги', () => _app.sharing.text(finalsText(log, students, exam: exam))),
              row('Таблица для Excel', () => _app.sharing.files([(name: 'Журнал ${widget.group}.csv', mime: 'text/csv', bytes: utf8.encode(journalCsv(log, students)))])),
            ],
            if (!log.blank || log.added) row('Очистить журнал предмета', _clear),
          ]);
        },
      );

  Future<void> _clear() async {
    if (!await confirm(context, title: 'Очистить журнал?', text: 'Все отметки группы ${widget.group} по этому предмету удалятся', ok: 'Очистить') || !mounted) return;
    final before = _app.store.journal.value;
    final app = _app;
    app.store.setJournal((j) => j.withoutClass(widget.subject, widget.group));
    showToast(context, 'Журнал очищен', action: 'Вернуть', onAction: () => app.store.setJournal((_) => before));
  }
}

class _Blank extends StatelessWidget {
  const _Blank({required this.title, required this.action, required this.onAction});
  final String title;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(20, 48, 20, 24), children: [
        Text(title.cased, textAlign: TextAlign.center, style: T.heading.copyWith(color: context.pal.text)),
        const SizedBox(height: 20),
        PrimaryButton(label: action, onTap: onAction),
      ]);
}

class _LabCell extends StatelessWidget {
  const _LabCell({required this.name, required this.number, required this.state, required this.width, required this.height, required this.onTap, required this.onHold});
  final String name;
  final int number;
  final String? state;
  final double width;
  final double height;
  final VoidCallback onTap;
  final VoidCallback onHold;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final done = labDone(state);
    return GestureDetector(
      onLongPress: onHold,
      child: Tap(
        label: '$name, лабораторная $number: ${labLabel[state] ?? 'не сдана'}',
        onTap: onTap,
        child: SizedBox(
          width: width,
          height: height,
          child: Center(
            child: Container(
              width: width - 10,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: state == null ? c.background : (done ? c.tint : c.changes), borderRadius: rounded(10)),
              child: switch (state) {
                null => Container(width: 8, height: 2, color: c.muted),
                labAccepted => AppIcon('check', size: 18, color: c.link),
                labRework => AppIcon('sync', size: 16, color: c.danger),
                final mark => FittedBox(child: Text(mark, style: T.subject.copyWith(fontWeight: FontWeight.w600, color: c.link))),
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _StudentSheet extends StatefulWidget {
  const _StudentSheet({required this.app, required this.subject, required this.group, required this.student});
  final AppController app;
  final String subject;
  final String group;
  final Student student;

  @override
  State<_StudentSheet> createState() => _StudentSheetState();
}

class _StudentSheetState extends State<_StudentSheet> {
  late final _note = TextEditingController(text: widget.app.store.journal.value.of(widget.subject, widget.group).notes[widget.student.id]);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _change(ClassLog Function(ClassLog log) change) => widget.app.store.setClass(widget.subject, widget.group, change);

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final id = widget.student.id;
    return ValueListenableBuilder<Journal>(
      valueListenable: widget.app.store.journal,
      builder: (context, journal, _) {
        final log = journal.of(widget.subject, widget.group);
        final debts = log.debts(id);
        Widget fact(String title, String value) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(children: [
                Expanded(child: Text(title, style: T.subject.copyWith(color: c.text))),
                const SizedBox(width: 12),
                ConstrainedBox(constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.45), child: Text(value, textAlign: TextAlign.end, style: T.subject.copyWith(color: c.muted))),
              ]),
            );
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SheetGroup(children: [
            if (log.labs > 0) fact('Лабораторные', '${log.labsDone(id)} из ${log.labs}'),
            if (debts.isNotEmpty) fact('Не сданы', debts.join(', ')),
            fact('Пропуски', '${log.missed(id)}'),
          ]),
          const SheetLabel('Допуск'),
          SegmentedPill(
            options: const ['По лабам', 'Допущен', 'Нет'],
            value: switch (log.admits[id]) { 'y' => 1, 'n' => 2, _ => 0 },
            height: 38,
            onChanged: (v) => _change((l) => l.withAdmit(id, switch (v) { 1 => true, 2 => false, _ => null })),
          ),
          const SheetLabel('Заметка'),
          SheetField(controller: _note, hint: 'Вариант, договорённости', lines: 4, onChanged: () => _change((l) => l.withNote(id, _note.text))),
          if (debts.isNotEmpty) ...[
            const SizedBox(height: 16),
            PrimaryButton(label: 'Отправить долги', secondary: true, onTap: () => widget.app.sharing.text('${widget.subject}\n${shortStudent(widget.student.name)}, не сданы лабораторные: ${debts.join(', ')}')),
          ],
        ]);
      },
    );
  }
}

import 'package:flutter/material.dart';

import '../data/schedule_model.dart';
import '../data/session_items.dart';
import '../domain/grades.dart';
import '../domain/schedule.dart';
import '../domain/session_result.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'derived.dart';
import 'icons.dart';
import 'lesson_card.dart';
import 'scope.dart';
import 'settings_group.dart';
import 'share_image.dart';
import 'sheet.dart';
import 'theme.dart';
import 'widgets.dart';

List<ResultRow> resultRows(ScheduleModel model, List<ExamResult> results, DateTime today, {Map<String, int> guesses = const {}}) {
  final marks = {for (final r in results) r.id: r.mark};
  final last = <String, SessionItem>{};
  for (final x in sessionItems(model)) {
    if (x.lesson.lesson.kind != 'consultation') last['${x.lesson.lesson.kind}|${x.lesson.lesson.subject}'] = x;
  }
  return [
    for (final e in last.entries)
      if (!e.value.date.isAfter(today) case final past) ResultRow(subject: e.value.lesson.lesson.subject, kind: e.value.lesson.lesson.kind, past: past, mark: past ? marks[e.key] : guesses[e.key]),
  ];
}

String averageLabel(double value) => decimalComma(value);

Future<void> askMark(BuildContext context, {required String title, required String kind, required int? mark, required ValueChanged<int?> onPick}) => showAppSheet<void>(
      context,
      title: title,
      builder: (ctx) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final m in kind == 'credit' ? creditMarks : examMarks)
          SheetChip(
            label: markLabel(kind, m),
            selected: mark == m,
            onTap: () {
              onPick(m);
              Navigator.of(ctx).pop();
            },
          ),
        if (mark != null)
          SheetChip(
            label: 'Убрать',
            selected: false,
            onTap: () {
              onPick(null);
              Navigator.of(ctx).pop();
            },
          ),
      ]),
    );

Future<void> askResult(BuildContext context, {required String subject, required String kind}) {
  final store = context.app.store;
  final id = '$kind|$subject';
  final mark = store.results.value.where((r) => r.id == id).firstOrNull?.mark;
  return askMark(context, title: subject, kind: kind, mark: mark, onPick: (m) => store.setResult(ExamResult(subject: subject, kind: kind, mark: m ?? 0), clear: m == null));
}

class ResultsPage extends StatefulWidget {
  const ResultsPage({super.key});

  @override
  State<ResultsPage> createState() => _ResultsPageState();
}

class _ResultsPageState extends State<ResultsPage> {
  final Map<String, int> _guesses = {};

  Future<void> _share(SessionTotals totals, String code) async {
    final app = context.app;
    final done = [for (final r in totals.rows) if (r.past && r.mark != null) r];
    try {
      final bytes = await resultImage(title: 'Моя сессия', note: code, average: totals.actual == null ? null : averageLabel(totals.actual!), rows: done);
      await app.sharing.files([(name: 'sessiya.png', mime: 'image/png', bytes: bytes)]);
    } catch (_) {
      if (mounted) showToast(context, 'Не удалось поделиться');
    }
  }

  void _pick(ResultRow row) {
    if (row.past) {
      askResult(context, subject: row.subject, kind: row.kind);
      return;
    }
    final id = '${row.kind}|${row.subject}';
    askMark(
      context,
      title: row.subject,
      kind: row.kind,
      mark: row.mark,
      onPick: (m) => setState(() => m == null ? _guesses.remove(id) : _guesses[id] = m),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.pal;
    return ListenableBuilder(
      listenable: Listenable.merge([app.model, app.store.results, app.clock]),
      builder: (context, _) {
        final model = app.model.value;
        final today = app.clock.value.today;
        final totals = SessionTotals(model == null ? const [] : resultRows(model, app.store.results.value, today, guesses: _guesses));
        final past = [for (final r in totals.rows) if (r.past) r];
        final ahead = [for (final r in totals.rows) if (!r.past) r];
        final ready = past.any((r) => r.mark != null);
        return PageScaffold(
          title: 'Итог сессии',
          actions: [
            if (ready) Tap(label: 'Поделиться итогом', onTap: () => _share(totals, model!.pkg.code), child: SizedBox(width: 56, height: 56, child: Center(child: AppIcon('share', size: 22, color: c.text)))),
          ],
          children: [
            if (totals.rows.isEmpty)
              const EmptyBox(icon: 'result', title: 'Экзаменов в расписании нет')
            else ...[
              SurfaceCard(
                padding: const EdgeInsets.all(20),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _Figure(label: 'Средний балл', value: totals.actual == null ? '–' : averageLabel(totals.actual!)),
                  if (totals.guessing) _Figure(label: 'Если так и сдам', value: averageLabel(totals.forecast!), color: c.link),
                  if (totals.credits > 0 && !totals.guessing) _Figure(label: 'Зачёты', value: '${totals.creditsPassed} из ${totals.credits}'),
                ]),
              ),
              if (past.isNotEmpty) ...[
                const SectionLabel('Сдано'),
                SettingsGroup(top: 0, children: [for (final r in past) _ResultLine(row: r, onTap: () => _pick(r))]),
              ],
              if (ahead.isNotEmpty) ...[
                const SectionLabel('Что будет, если получу'),
                SettingsGroup(top: 0, children: [for (final r in ahead) _ResultLine(row: r, onTap: () => _pick(r))]),
              ],
            ],
          ],
        );
      },
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value, this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: T.captionSemi.copyWith(color: c.muted)),
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: T.display.copyWith(color: color ?? c.text))),
      ]),
    );
  }
}

class _ResultLine extends StatelessWidget {
  const _ResultLine({required this.row, required this.onTap});
  final ResultRow row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final mark = row.mark;
    return Tap(
      label: '${row.subject}, ${mark == null ? 'оценки нет' : markLabel(row.kind, mark)}',
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(row.subject, style: T.subject.copyWith(color: c.text)),
              const SizedBox(height: 4),
              KindChip(kind: row.kind),
            ]),
          ),
          const SizedBox(width: 12),
          if (mark == null)
            Text(row.past ? 'Записать' : 'Прикинуть', style: T.captionSemi.copyWith(color: c.link))
          else
            Text(markLabel(row.kind, mark), style: (row.kind == 'credit' ? T.captionSemi : T.lessonTitle).copyWith(color: mark == 2 || (row.kind == 'credit' && mark == 0) ? c.danger : (row.past ? c.text : c.link))),
        ]),
      ),
    );
  }
}

String waitingLabel(ResultRow row) => '${kindLabel[row.kind]}: ${row.subject}';

bool recentlyPassed(DateTime date, DateTime today) => daysBetween(date, today) >= 0 && daysBetween(date, today) <= 14;

import 'package:flutter/material.dart';

import '../data/schedule_model.dart';
import '../data/specs.dart';
import '../data/store.dart';
import '../domain/campus_places.dart';
import '../domain/collate.dart';
import '../domain/directory.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'not_found.dart';
import 'scope.dart';
import 'services.dart';
import 'widgets.dart';

List<String> modelSubjects(ScheduleModel? model) {
  if (model == null) return const [];
  return {for (final l in model.pkg.lessons) l.subject, for (final e in model.pkg.planned) e.subject}.toList()..sort(compareRu);
}

int matchRank(String text, String query) {
  final value = text.toLowerCase();
  if (value == query) return 0;
  if (value.startsWith(query)) return 1;
  if (value.contains(' $query')) return 2;
  final words = query.split(RegExp(r'\s+'));
  if (words.every(value.contains)) return value.contains(query) ? 3 : 4;
  return -1;
}

List<E> bestMatches<E>(Iterable<E> items, String query, String Function(E item) text, {int limit = 5}) {
  final ranked = [for (final x in items) if (matchRank(text(x), query) case final rank when rank >= 0) (rank: rank, item: x)];
  return stableSorted(ranked, (a, b) => a.rank - b.rank).take(limit).map((x) => x.item).toList();
}

class EverywhereHits extends StatelessWidget {
  const EverywhereHits({super.key, required this.query, required this.onOpen});
  final String query;
  final void Function(RecentSearch entry) onOpen;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final date = ymd(app.clock.value.today);
    return ListenableBuilder(
      listenable: Listenable.merge([app.hub.watch(teachersSpec()), app.hub.watch(roomsSpec()), app.model, app.store.notes, app.store.deadlines, app.store.topics]),
      builder: (context, _) {
        final teachersState = app.hub.watch(teachersSpec(), refresh: false).value;
        final roomsState = app.hub.watch(roomsSpec(), refresh: false).value;
        final found = bestMatches(servicesOf(app), query, (s) => s.name);
        final subjects = bestMatches(modelSubjects(app.model.value), query, (s) => s);
        final teachers = bestMatches(teachersState.data ?? const <TeacherHit>[], query, (t) => '${fullTeacherName(t.name, app.names)} ${t.name}', limit: 8);
        final groups = bestMatches(app.groups.value, query, (g) => g.code, limit: 8);
        final rooms = bestMatches(roomsState.data?.free ?? const <FreeRoom>[], query, (r) => r.label, limit: 8);
        final places = RegExp(r'^\d').hasMatch(query.trim()) ? const <PlaceHit>[] : searchPlaces(query, limit: 6).where((p) => p.route == null).toList();
        final notes = bestMatches(app.store.notes.value, query, (n) => '${n.title} ${n.text}');
        final deadlines = bestMatches(app.store.deadlines.value, query, (d) => '${d.title} ${d.details}');
        final tickets = bestMatches(app.store.topics.value, query, (t) => '${t.title} ${t.answer}');
        final sections = <(String, List<Widget>)>[
          ('Сервисы', [for (final s in found) MenuRow(icon: s.icon, title: s.name, onTap: () => context.open(s.route))]),
          ('Предметы', [for (final s in subjects) MenuRow(icon: 'lecture', title: s, onTap: () => context.open('subject', {'name': s}))]),
          ('Группы', [for (final g in groups) MenuRow(icon: 'people', title: g.code, onTap: () => onOpen(RecentSearch(g.code, 'group', {'group': g.code})))]),
          ('Преподаватели', [for (final t in teachers) MenuRow(icon: 'teacher', title: fullTeacherName(t.name, app.names), onTap: () => onOpen(RecentSearch(t.name, 'teacher', {'name': t.name})))]),
          ('Аудитории', [for (final r in rooms) MenuRow(icon: 'room', title: 'Аудитория ${r.label}', onTap: () => onOpen(RecentSearch('Аудитория ${r.label}', 'room', {'room': r.label, 'date': date})))]),
          ('Кафедры и службы', [for (final p in places) MenuRow(icon: p.icon, title: p.title, detail: p.detail, onTap: () => context.open('campus', {'building': p.spot.room ?? p.spot.building}))]),
          ('Билеты', [for (final t in tickets) MenuRow(icon: 'cards', title: t.title, detail: t.subject, onTap: () => context.open('ticket', {'subject': t.subject, 'id': t.id}))]),
          ('Дедлайны', [for (final d in deadlines) MenuRow(icon: 'deadline', title: d.title, onTap: () => context.open('deadlines'))]),
          ('Заметки', [for (final n in notes) MenuRow(icon: 'note', title: n.title.isNotEmpty ? n.title : n.text.split('\n').first, onTap: () => context.open('note', {'id': n.id}))]),
        ].where((s) => s.$2.isNotEmpty);
        if (sections.isEmpty) return [teachersState, roomsState].any((s) => !s.hasData && s.error == null) ? const SkeletonBox() : const NothingFound(hint: '');
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (title, rows) in sections) ...[SectionLabel(title), RowsCard(children: rows)],
        ]);
      },
    );
  }
}

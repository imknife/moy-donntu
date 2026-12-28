import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../domain/attendance.dart';
import '../domain/deadline.dart';
import '../domain/evening.dart';
import '../domain/exam_topics.dart';
import '../domain/schedule.dart';
import '../domain/subject_card.dart';
import '../domain/time_utils.dart';
import 'app_controller.dart';
import 'config.dart';
import 'feed.dart';
import 'native_bridge.dart';
import 'schedule_model.dart';
import 'session_items.dart';
import 'store.dart';

const widgetDays = 21;

const widgetRows = 20;

Map<String, dynamic> widgetSnapshot(ScheduleModel? model, Map<String, String> names, DateTime today, Prefs prefs, Selection selection, int nowMillis, {String? apiUrl, String teacher = '', List<ExamTopic> topics = const [], List<Deadline> deadlines = const [], SubjectCards subjects = const {}, ScheduleModel? own, int feedVersion = 0}) {
  if (model == null) {
    return {'group': teacher.isNotEmpty ? teacher : 'Выберите группу', 'updatedAt': nowMillis, 'live': false, 'remind': 0, 'days': <Object>[], 'exams': own == null ? const <Object>[] : widgetExams(own, today, topics, subjects), 'deadlines': widgetDeadlines(deadlines)};
  }
  final days = [
    for (var i = 0; i < widgetDays; i++)
      () {
        final date = addDays(today, i);
        return {
          'date': ymd(date),
          'lessons': [
            for (final it in model.items(date))
              {
                'start': it.bell.startMinutes,
                'end': it.bell.endMinutes,
                'subject': shownSubject(subjects, it.lesson.subject),
                'kind': kindLabel[it.lesson.kind] ?? '',
                'rooms': roomsLabel(it.lesson),
                'teacher': teacher.isNotEmpty ? [for (final g in it.lesson.stream) g.code].join(', ') : teachersLabel(it.lesson, names),
                'change': it.change,
              },
          ],
        };
      }(),
  ];
  final sub = selection.subgroup;
  final forTeacher = teacher.isNotEmpty;
  return {
    'group': forTeacher ? teacher : '${model.pkg.code}${sub > 0 ? ' · $sub п/г' : ''}',
    'updatedAt': nowMillis,
    'live': prefs.lockscreen,
    'persistent': prefs.persistent,
    'remind': prefs.reminders ? prefs.notificationMinutes : 0,
    'changeAlerts': forTeacher ? false : prefs.changeAlerts,
    'groupCode': forTeacher ? '' : model.pkg.code,
    'seen': forTeacher ? 0 : model.pkg.version,
    'apiUrl': apiUrl ?? '',
    'feedUrl': dataFeed,
    'feedVersion': feedVersion,
    'days': days,
    'exams': widgetExams(own ?? model, today, topics, subjects),
    'deadlines': widgetDeadlines(deadlines),
  };
}

List<Map<String, dynamic>> widgetExams(ScheduleModel model, DateTime today, List<ExamTopic> topics, SubjectCards subjects) => [
      for (final x in upcomingSession(model, today, 0).where((x) => x.lesson.lesson.kind != 'consultation').take(widgetRows))
        {
          'date': ymd(x.date),
          'start': x.lesson.bell.startMinutes,
          'end': x.lesson.bell.endMinutes,
          'subject': shownSubject(subjects, x.lesson.lesson.subject),
          'kind': kindLabel[x.lesson.lesson.kind] ?? '',
          'rooms': roomsLabel(x.lesson.lesson) == noRoomLabel ? '' : roomsLabel(x.lesson.lesson),
          'ready': topicsOf(topics, x.lesson.lesson.subject).isEmpty ? -1 : readiness(topicsOf(topics, x.lesson.lesson.subject)),
        },
    ];

List<Map<String, dynamic>> widgetDeadlines(List<Deadline> all) => [
      for (final d in ([for (final d in all) if (!d.done && d.dueDate != null) d]..sort(deadlineOrder)).take(widgetRows))
        {'title': d.title, 'due': d.due, 'minute': d.time == null ? -1 : toMinutes(d.time!), 'subject': d.subject ?? ''},
    ];

String snapshotFingerprint(Map<String, dynamic> snapshot) => jsonEncode(Map<String, dynamic>.of(snapshot)..remove('updatedAt'));

class WidgetSync {
  WidgetSync(this._app, this._bridge);
  final AppController _app;
  final NativeBridge _bridge;
  String _last = '';
  String? _evening;
  Future<void> _queue = Future.value();
  Timer? _debounce;

  late final Listenable _sources = Listenable.merge([_app.model, _app.teacherModel, _app.store.prefs, _app.store.selection, _app.store.topics, _app.store.deadlines, _app.store.subjects, _app.clock]);

  void start() {
    if (!_bridge.available) return;
    _sources.addListener(schedule);
    schedule();
  }

  void stop() {
    _debounce?.cancel();
    if (_bridge.available) _sources.removeListener(schedule);
  }

  void schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => unawaited(publish()));
  }

  Future<void> publish() {
    final teacher = _app.store.prefs.value.activeTeacher;
    final source = teacher.isEmpty ? _app.model.value : _app.teacherModel.value;
    final snapshot = widgetSnapshot(source, _app.names, _app.clock.value.today, _app.store.prefs.value, _app.store.selection.value, DateTime.now().millisecondsSinceEpoch, apiUrl: AppConfig.apiUrl, teacher: teacher, topics: _app.store.topics.value, deadlines: _app.store.deadlines.value, subjects: _app.store.subjects.value, own: _app.model.value, feedVersion: _app.bytes.version);
    final fingerprint = snapshotFingerprint(snapshot);
    final json = jsonEncode(snapshot);
    _queue = _queue.catchError((Object _) {}).then((_) async {
      if (fingerprint == _last) return;
      if (await _bridge.sync(json)) _last = fingerprint;
    }).then((_) => _syncEvening(source));
    return _queue;
  }

  List<EveningNote> _notes(ScheduleModel? model) {
    final own = _app.model.value ?? model;
    if (own == null) return const [];
    final prefs = _app.store.prefs.value;
    final today = _app.clock.value.today;
    final now = _app.clock.now().millisecondsSinceEpoch;
    final exams = prefs.examAlerts ? examNotes(session: upcomingSession(own, today, 0), nowMillis: now, topics: _app.store.topics.value) : const <EveningNote>[];
    final taken = {for (final n in exams) if (n.title.startsWith('Завтра')) n.at};
    return [
      if (prefs.evening && model != null) ...eveningNotes(items: model.items, today: today, nowMillis: now).where((n) => !taken.contains(n.at)),
      ...exams,
      if (prefs.ticketAlerts) ...ticketNotes(session: upcomingSession(own, today, 0), topics: _app.store.topics.value, today: today, nowMillis: now),
      if (prefs.markAlerts) ...markNotes(lessons: (day) => countedLessons(own.items(day)).toList(), today: today, nowMillis: now),
    ];
  }

  Future<void> _syncEvening(ScheduleModel? model) async {
    final notes = _notes(model);
    final key = notes.map((n) => '${n.id}|${n.at}|${n.title}|${n.body}|${n.page}').join('\n');
    if (key == _evening) return;
    final live = {for (final n in notes) n.id};
    final stale = [
      for (final (base, count) in const [(eveningIdBase, eveningDays), (examIdBase, examNotesLimit), (markIdBase, eveningDays), (ticketIdBase, eveningDays)])
        for (var i = 0; i < count; i++)
          if (!live.contains(base + i)) base + i,
    ];
    if (await _bridge.replaceManual(stale, [for (final n in notes) (id: n.id, at: n.at, title: n.title, body: n.body, page: n.page)])) _evening = key;
  }
}

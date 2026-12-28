import 'ace.dart';
import 'attendance.dart';
import 'badges.dart';
import 'deadline.dart';
import 'exam_topics.dart';
import 'grades.dart';
import 'notes.dart';
import 'schedule.dart';
import 'session_result.dart';
import 'study_log.dart';
import 'time_utils.dart';

const firstRecapYear = 2026;

int recapYear(DateTime today) => today.month == 12 && today.day >= 25 ? today.year : today.year - 1;

bool recapSeason(DateTime today) => (today.month == 12 && today.day >= 25) || (today.month == 1 && today.day <= 15);

typedef Counted = ({String name, int count});

class YearRecap {
  const YearRecap({
    required this.year,
    this.from = '',
    this.pairs = 0,
    this.minutes = 0,
    this.days = 0,
    this.weekdays = const [0, 0, 0, 0, 0, 0, 0],
    this.busiest = '',
    this.busiestPairs = 0,
    this.peaks = 0,
    this.subjects = const [],
    this.teacher = (name: '', count: 0),
    this.room = (name: '', count: 0),
    this.early = 0,
    this.windows = 0,
    this.visits = 0,
    this.streak = 0,
    this.notes = 0,
    this.tickets = 0,
    this.deadlines = 0,
    this.studied = 0,
    this.badges = const [],
  });
  final int year;
  final String from;
  final int pairs;
  final int minutes;
  final int days;
  final List<int> weekdays;
  final String busiest;
  final int busiestPairs;
  final int peaks;
  final List<Counted> subjects;
  final Counted teacher;
  final Counted room;
  final int early;
  final int windows;
  final int visits;
  final int streak;
  final int notes;
  final int tickets;
  final int deadlines;
  final int studied;
  final List<String> badges;

  bool get empty => pairs == 0 && tickets == 0 && deadlines == 0 && studied == 0;

  int get hours => (minutes / 60).round();

  String get since {
    final day = parseYmd(from);
    return day == null ? '' : 'с ${monthsGenitive[day.month - 1]}';
  }

  factory YearRecap.fromJson(Map<String, dynamic> j) {
    Counted pair(Object? raw) => raw is List && raw.length == 2 ? (name: raw[0] as String, count: (raw[1] as num).toInt()) : (name: '', count: 0);
    int n(String key) => (j[key] as num?)?.toInt() ?? 0;
    final weekdays = [for (final v in (j['weekdays'] as List? ?? const [])) (v as num).toInt()];
    return YearRecap(
      year: n('year'),
      from: j['from'] as String? ?? '',
      pairs: n('pairs'),
      minutes: n('minutes'),
      days: n('days'),
      weekdays: weekdays.length == 7 ? weekdays : const [0, 0, 0, 0, 0, 0, 0],
      busiest: j['busiest'] as String? ?? '',
      busiestPairs: n('busiestPairs'),
      peaks: n('peaks'),
      subjects: [for (final s in (j['subjects'] as List? ?? const [])) pair(s)],
      teacher: pair(j['teacher']),
      room: pair(j['room']),
      early: n('early'),
      windows: n('windows'),
      visits: n('visits'),
      streak: n('streak'),
      notes: n('notes'),
      tickets: n('tickets'),
      deadlines: n('deadlines'),
      studied: n('studied'),
      badges: [for (final b in (j['badges'] as List? ?? const [])) b as String],
    );
  }

  Map<String, dynamic> toJson() => {
        'year': year,
        'from': from,
        'pairs': pairs,
        'minutes': minutes,
        'days': days,
        'weekdays': weekdays,
        'busiest': busiest,
        'busiestPairs': busiestPairs,
        'peaks': peaks,
        'subjects': [for (final s in subjects) [s.name, s.count]],
        'teacher': [teacher.name, teacher.count],
        'room': [room.name, room.count],
        'early': early,
        'windows': windows,
        'visits': visits,
        'streak': streak,
        'notes': notes,
        'tickets': tickets,
        'deadlines': deadlines,
        'studied': studied,
        'badges': badges,
      };
}

List<Counted> _ranked(Map<String, int> counts) => [for (final e in counts.entries) (name: e.key, count: e.value)]..sort((a, b) => a.count == b.count ? a.name.compareTo(b.name) : b.count - a.count);

Counted _first(Map<String, int> counts) => _ranked(counts).firstOrNull ?? (name: '', count: 0);

YearRecap yearRecap({
  required int year,
  required DateTime today,
  required int minute,
  List<DayLesson> Function(DateTime day)? items,
  String? semesterStart,
  List<LessonMark> marks = const [],
  List<ExamTopic> topics = const [],
  List<Deadline> deadlines = const [],
  List<StudyEntry> study = const [],
  List<Note> notes = const [],
  Visits visits = const Visits(),
  List<String> badges = const [],
}) {
  final start = '$year-01-01', end = '$year-12-31';
  bool inYear(String date) => date.compareTo(start) >= 0 && date.compareTo(end) <= 0;
  final dropped = {for (final m in marks) if (m.visit != Visit.present) m.id};
  final past = items == null
      ? const <PastLesson>[]
      : [for (final p in pastLessons(items: items, semesterStart: semesterStart, today: today, minute: minute)) if (inYear(ymd(p.date)) && !dropped.contains('${ymd(p.date)}|${p.lesson.key}')) p];
  final byDay = <DateTime, List<DayLesson>>{};
  final subjects = <String, int>{}, teachers = <String, int>{}, rooms = <String, int>{};
  final weekdays = List.filled(7, 0);
  final slots = <String>{};
  var minutes = 0;
  for (final p in past) {
    byDay.putIfAbsent(p.date, () => []).add(p.lesson);
    if (!slots.add('${ymd(p.date)}|${p.lesson.num}')) continue;
    minutes += p.lesson.bell.endMinutes - p.lesson.bell.startMinutes;
    weekdays[isoDay(p.date) - 1]++;
    final lesson = p.lesson.lesson;
    subjects[lesson.subject] = (subjects[lesson.subject] ?? 0) + 1;
    for (final t in lesson.teachers) {
      teachers[t.name] = (teachers[t.name] ?? 0) + 1;
    }
    for (final r in lesson.rooms) {
      if (!r.placeholder) rooms[r.label] = (rooms[r.label] ?? 0) + 1;
    }
  }
  DateTime? busiest;
  var busiestPairs = 0, peaks = 0, early = 0, windows = 0;
  for (final e in byDay.entries) {
    final nums = {for (final it in e.value) it.num}.toList()..sort();
    if (nums.length > busiestPairs) (busiest, busiestPairs, peaks) = (e.key, nums.length, 0);
    if (nums.length == busiestPairs) peaks++;
    if (e.value.any((it) => it.bell.startMinutes <= 8 * 60 + 15)) early++;
    windows += nums.last - nums.first + 1 - nums.length;
  }
  return YearRecap(
    year: year,
    from: past.isEmpty ? '' : ymd(past.first.date),
    pairs: slots.length,
    minutes: minutes,
    days: byDay.length,
    weekdays: weekdays,
    busiest: busiest == null ? '' : ymd(busiest),
    busiestPairs: busiestPairs,
    peaks: peaks,
    subjects: _ranked(subjects).take(3).toList(),
    teacher: _first(teachers),
    room: _first(rooms),
    early: early,
    windows: windows,
    visits: year == firstRecapYear ? visits.total : 0,
    streak: year == firstRecapYear ? visits.best : 0,
    notes: notes.where((n) => inYear(n.updatedAt.split('T').first)).length,
    tickets: topics.where((t) => t.done && (t.due == null || t.due!.compareTo(start) >= 0)).length,
    deadlines: deadlines.where((d) => d.done && inYear(d.due)).length,
    studied: study.where((e) => inYear(e.date)).fold(0, (sum, e) => sum + e.minutes),
    badges: badges,
  );
}

class YearGrades {
  const YearGrades({this.marks = const {}, this.credits = 0});
  final Map<int, int> marks;
  final int credits;

  int get graded => marks.values.fold(0, (sum, n) => sum + n);

  double? get average => graded == 0 ? null : marks.entries.fold(0, (sum, e) => sum + e.key * e.value) / graded;

  int get fives => marks[5] ?? 0;

  bool get empty => graded == 0 && credits == 0;
}

int? _yearOfDate(String? raw) {
  final m = RegExp(r'^(\d{4})-\d{2}-\d{2}|^\d{2}\.\d{2}\.(\d{4})').firstMatch(raw ?? '');
  return m == null ? null : int.parse(m[1] ?? m[2]!);
}

YearGrades yearGrades(int year, {ZachBook? book, List<ExamResult> results = const []}) {
  final marks = <int, int>{};
  var credits = 0;
  if (book != null) {
    final bySem = <int, Set<int>>{};
    for (final r in book.rows) {
      final at = _yearOfDate(r.dateExam);
      if (at != null) bySem.putIfAbsent(r.sem, () => {}).add(at);
    }
    for (final r in book.rows) {
      final at = _yearOfDate(r.dateExam);
      final own = at == null ? (bySem[r.sem]?.length == 1 && bySem[r.sem]!.first == year) : at == year;
      if (!own) continue;
      if (hasGrade(r)) {
        marks[r.markNumber!] = (marks[r.markNumber!] ?? 0) + 1;
      } else if (gradeBadge(r).tone == GradeTone.credit) {
        credits++;
      }
    }
  }
  if (marks.isEmpty && credits == 0) {
    for (final r in results) {
      if (_yearOfDate(r.date) != year) continue;
      if (r.kind == 'credit') {
        if (r.mark == 1) credits++;
      } else {
        marks[r.mark] = (marks[r.mark] ?? 0) + 1;
      }
    }
  }
  return YearGrades(marks: marks, credits: credits);
}

class YearType {
  const YearType(this.title, this.joke, this.art);
  final String title;
  final String joke;
  final String art;
}

YearType yearType(YearRecap r) {
  final share = r.days == 0 ? 0.0 : r.early / r.days;
  final options = <(double, YearType)>[
    (r.tickets / 30, YearType('Ходячий билет', '${r.tickets} ${plural(r.tickets, 'билет', 'билета', 'билетов')} в голове. Шпаргалки ушли на пенсию.', 'cards')),
    (r.studied / 300, const YearType('Повелитель таймера', 'Помидоры созревают по твоему расписанию.', 'clock')),
    (r.deadlines / 10, YearType('Укротитель дедлайнов', 'Закрыто дедлайнов: ${r.deadlines}. Догнать не успел ни один.', 'rocket')),
    (r.notes / 15, const YearType('Летописец', 'Если это было на паре, оно записано.', 'quill')),
    (r.streak / 21, YearType('Железная привычка', '${r.streak} ${plural(r.streak, 'день', 'дня', 'дней')} подряд. Лисёнок сверяет по тебе часы.', 'comet')),
    (r.early >= 10 ? share / 0.6 : 0, YearType('Жаворонок', '${r.early} ${plural(r.early, 'раз', 'раза', 'раз')} к первой паре. Петухи берут уроки.', 'sun')),
    (r.busiestPairs / 5.5, YearType('Марафонец', '${pluralLessons(r.busiestPairs)} за день. Олимпийский комитет заинтересован.', 'flame')),
    (r.windows / 45, YearType('Хранитель окон', '${r.windows} ${plural(r.windows, 'окно', 'окна', 'окон')} между парами. Проветрено отлично.', 'cocoa')),
  ];
  var best = options.first;
  for (final o in options) {
    if (o.$1 > best.$1) best = o;
  }
  return best.$1 >= 0.6 ? best.$2 : const YearType('Исследователь', 'Всё самое интересное только начинается.', 'compass');
}

class YearBook {
  const YearBook({this.saved = const {}, this.hidden = 0});
  final Map<int, YearRecap> saved;
  final int hidden;

  YearBook keep(YearRecap recap) => YearBook(saved: {...saved, recap.year: recap}, hidden: hidden);

  YearBook hide(int year) => YearBook(saved: saved, hidden: year);

  YearRecap pick(YearRecap live, DateTime today) {
    final old = saved[live.year];
    return old != null && today.year > live.year && old.pairs >= live.pairs ? old : live;
  }

  factory YearBook.fromJson(Map<String, dynamic> j) {
    try {
      return YearBook(
        saved: {for (final raw in (j['saved'] as List? ?? const [])) (raw['year'] as num).toInt(): YearRecap.fromJson(raw as Map<String, dynamic>)},
        hidden: (j['hidden'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return const YearBook();
    }
  }

  Map<String, dynamic> toJson() => {'saved': [for (final r in saved.values) r.toJson()], 'hidden': hidden};
}

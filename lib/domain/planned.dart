import 'holidays.dart';
import 'models.dart';
import 'time_utils.dart';

enum Repeat { once, weekly, biweekly }

const repeatLabel = {Repeat.once: 'Один раз', Repeat.weekly: 'Каждую неделю', Repeat.biweekly: 'Через неделю'};

const sessionKinds = {'credit', 'consultation', 'exam'};

const plannedNumBase = 1000;

const unpublishedPeriod = 'unpublished';

class PlannedEvent {
  const PlannedEvent({
    this.id = '',
    required this.date,
    required this.start,
    required this.end,
    required this.kind,
    required this.subject,
    this.rooms = const [],
    this.teachers = const [],
    this.groups = const [],
    this.repeat = Repeat.once,
    this.until,
  });
  final String id;
  final String date;
  final String start;
  final String end;
  final String kind;
  final String subject;
  final List<String> rooms;
  final List<String> teachers;
  final List<String> groups;
  final Repeat repeat;
  final String? until;

  bool get own => id.isNotEmpty;

  int get startMinutes => toMinutes(start);

  String get key => own ? 'own-$id' : 'plan-$kind-$start-$subject';

  bool occursOn(DateTime day) {
    final value = ymd(day);
    if (repeat == Repeat.once) return value == date;
    if (value.compareTo(date) < 0 || (until != null && value.compareTo(until!) > 0)) return false;
    final first = parseYmd(date);
    if (first == null) return false;
    return daysBetween(first, day) % (repeat == Repeat.weekly ? 7 : 14) == 0;
  }

  PlannedEvent withGroups(List<String> codes) => PlannedEvent(id: id, date: date, start: start, end: end, kind: kind, subject: subject, rooms: rooms, teachers: teachers, groups: codes, repeat: repeat, until: until);

  Bell get bell => Bell(num: plannedNumBase + startMinutes, start: start, end: end, startMinutes: startMinutes, endMinutes: toMinutes(end));

  Lesson lessonOn(DateTime day) => Lesson(
        day: isoDay(day),
        num: bell.num,
        week: 'BOTH',
        subgroup: 0,
        subject: subject,
        kind: kind,
        rooms: [for (final r in rooms) roomFromLabel(r)],
        teachers: [for (final t in teachers) Teacher(rank: '', name: t)],
        stream: [for (final g in groups) StreamGroup(code: g, subgroup: 0)],
      );

  factory PlannedEvent.fromJson(Map<String, dynamic> j) => PlannedEvent(
        id: j['id'] as String? ?? '',
        date: j['date'] as String,
        start: j['start'] as String,
        end: j['end'] as String,
        kind: j['kind'] as String? ?? 'other',
        subject: j['subject'] as String,
        rooms: [for (final r in (j['rooms'] as List? ?? const [])) r as String],
        teachers: [for (final t in (j['teachers'] as List? ?? const [])) t as String],
        groups: [for (final g in (j['groups'] as List? ?? const [])) g as String],
        repeat: Repeat.values.firstWhere((r) => r.name == j['repeat'], orElse: () => Repeat.once),
        until: j['until'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'start': start,
        'end': end,
        'kind': kind,
        'subject': subject,
        if (rooms.isNotEmpty) 'rooms': rooms,
        if (teachers.isNotEmpty) 'teachers': teachers,
        if (groups.isNotEmpty) 'groups': groups,
        if (repeat != Repeat.once) 'repeat': repeat.name,
        if (until != null) 'until': until,
      };
}

final _roomShape = RegExp(r'^(\d{1,2})\.(\d)\d{2}[а-яa-z]?$', caseSensitive: false);

Room roomFromLabel(String label) {
  final m = _roomShape.firstMatch(label.trim());
  return Room(label: label.trim(), building: m == null ? null : int.parse(m[1]!), floor: m == null ? null : int.parse(m[2]!), placeholder: label.trim().isEmpty);
}

int plannedOrder(PlannedEvent a, PlannedEvent b) {
  final byDate = a.date.compareTo(b.date);
  return byDate != 0 ? byDate : a.startMinutes - b.startMinutes;
}

class SessionBook {
  const SessionBook({this.from = '', this.to = '', this.groups = const {}, this.calendars = const {}});
  static const empty = SessionBook();
  final Map<String, AcademicCalendar> calendars;
  final String from;
  final String to;
  final Map<String, List<PlannedEvent>> groups;

  factory SessionBook.fromJson(Map<String, dynamic> j) => SessionBook(
        from: j['from'] as String? ?? '',
        to: j['to'] as String? ?? '',
        groups: {
          for (final e in ((j['groups'] as Map?) ?? const {}).entries) e.key as String: [for (final x in e.value as List) PlannedEvent.fromJson(x as Map<String, dynamic>)],
        },
        calendars: {
          for (final c in (j['calendars'] as List?) ?? const [])
            for (final g in (c as Map)['groups'] as List)
              g as String: AcademicCalendar(
                periods: [for (final p in c['periods'] as List) Period(kind: (p as Map)['kind'] as String, from: p['from'] as String, to: p['to'] as String)],
                holidays: publicHolidays,
              ),
        },
      );

  List<PlannedEvent> forGroup(String code) => groups[code] ?? const [];

  List<PlannedEvent> forTeacher(String name) {
    final merged = <String, PlannedEvent>{};
    for (final entry in groups.entries) {
      for (final e in entry.value) {
        if (!e.teachers.contains(name)) continue;
        final key = '${e.date}|${e.start}|${e.end}|${e.kind}|${e.subject}|${e.rooms.join(',')}';
        merged[key] = e.withGroups([...?merged[key]?.groups, entry.key]);
      }
    }
    return merged.values.toList()..sort(plannedOrder);
  }

  AcademicCalendar? calendarFor(GroupPackage pkg) {
    final published = pkg.calendar ?? calendars[pkg.code];
    final start = pkg.semesterStart;
    if (published != null) return start == null ? published : _withoutNextSemester(published, start);
    final first = parseYmd(from);
    if (start == null || first == null || forGroup(pkg.code).isEmpty) return null;
    final newYear = DateTime.utc(first.year - 1, 12, 31);
    return AcademicCalendar(
      periods: [
        Period(kind: 'study', from: start, to: ymd(addDays(newYear, -1))),
        Period(kind: 'break', from: ymd(newYear), to: ymd(addDays(first, -1))),
        Period(kind: 'exams', from: from, to: to),
        Period(kind: unpublishedPeriod, from: ymd(addDays(parseYmd(to)!, 1)), to: ymd(addDays(first, 200))),
      ],
      holidays: publicHolidays,
    );
  }

  static AcademicCalendar _withoutNextSemester(AcademicCalendar calendar, String start) {
    String? end;
    for (final p in calendar.periods) {
      if (p.kind == 'exams' && p.from.compareTo(start) > 0 && (end == null || p.to.compareTo(end) < 0)) end = p.to;
    }
    bool later(Period p) => end != null && p.kind == 'study' && p.from.compareTo(end) > 0;
    if (!calendar.periods.any(later)) return calendar;
    return AcademicCalendar(
      periods: [for (final p in calendar.periods) later(p) ? Period(kind: unpublishedPeriod, from: p.from, to: p.to) : p],
      holidays: calendar.holidays,
    );
  }

  GroupPackage apply(GroupPackage pkg, {List<PlannedEvent> own = const []}) {
    final events = [...forGroup(pkg.code), ...own];
    final calendar = calendarFor(pkg);
    if (events.isEmpty && identical(calendar, pkg.calendar)) return pkg;
    return pkg.copyWith(planned: events, calendar: calendar);
  }
}

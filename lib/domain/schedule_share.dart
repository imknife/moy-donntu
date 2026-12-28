import 'dart:convert';

import 'schedule.dart';
import 'time_utils.dart';

enum SharePeriod { day, week, session, semester }

const sharePeriodLabel = {SharePeriod.day: 'День', SharePeriod.week: 'Неделя', SharePeriod.session: 'Сессия', SharePeriod.semester: 'Семестр'};

typedef ShareDay = ({DateTime date, List<DayLesson> items});

List<ShareDay> shareDays(List<DayLesson> Function(DateTime day) items, DateTime from, DateTime to, {bool Function(DayLesson item)? where}) {
  final out = <ShareDay>[];
  for (var day = startOfDay(from); !day.isAfter(to); day = addDays(day, 1)) {
    final list = [for (final it in items(day)) if (where == null || where(it)) it];
    if (list.isNotEmpty) out.add((date: day, items: list));
  }
  return out;
}

int shareCount(List<ShareDay> days) => days.fold(0, (sum, d) => sum + d.items.length);

String shareRange(DateTime from, DateTime to) {
  if (sameDay(from, to)) return '${dayNames[isoDay(from)]}, ${formatDayDate(from)}';
  if (from.month == to.month && from.year == to.year) return '${from.day}–${formatDayDate(to)}';
  return '${formatDayDate(from)} – ${formatDayDate(to)}';
}

String shareText(String title, List<ShareDay> days, Map<String, String> names) {
  final out = StringBuffer(title);
  for (final day in days) {
    out.write('\n\n${dayNames[isoDay(day.date)]}, ${formatDayDate(day.date)}');
    for (final it in day.items) {
      final details = [kindLabel[it.lesson.kind] ?? 'Занятие', if (roomsLabel(it.lesson) != noRoomLabel) 'ауд. ${roomsLabel(it.lesson)}', if (it.lesson.teachers.isNotEmpty) teachersLabel(it.lesson, names)];
      out.write('\n${shortTime(it.bell.start)}–${shortTime(it.bell.end)} ${it.lesson.subject}\n${details.join(' · ')}');
    }
  }
  return out.toString();
}

String icsEscape(String text) => text.replaceAll('\\', '\\\\').replaceAll(';', '\\;').replaceAll(',', '\\,').replaceAll('\r\n', '\\n').replaceAll('\n', '\\n');

String icsFold(String line) {
  if (utf8.encode(line).length <= 75) return line;
  final out = StringBuffer();
  var width = 0;
  for (final rune in line.runes) {
    final char = String.fromCharCode(rune);
    final size = utf8.encode(char).length;
    if (width + size > 75) {
      out.write('\r\n ');
      width = 1;
    }
    out.write(char);
    width += size;
  }
  return out.toString();
}

String _stamp(DateTime utc) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${utc.year}${two(utc.month)}${two(utc.day)}T${two(utc.hour)}${two(utc.minute)}${two(utc.second)}Z';
}

String icsCalendar({required String name, required List<ShareDay> days, required Map<String, String> names, required DateTime now, int alarmMinutes = 15}) {
  final lines = <String>['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//Мой ДонНТУ//Расписание//RU', 'CALSCALE:GREGORIAN', 'METHOD:PUBLISH', 'X-WR-CALNAME:${icsEscape(name)}'];
  for (final day in days) {
    DateTime at(int minutes) => day.date.add(Duration(minutes: minutes - mskOffsetMin));
    for (final it in day.items) {
      final kind = kindLabel[it.lesson.kind] ?? 'Занятие';
      final uid = base64Url.encode(utf8.encode('$name|${it.key}')).replaceAll('=', '');
      lines.addAll([
        'BEGIN:VEVENT',
        'UID:${ymd(day.date)}-$uid@mydonntu.ru',
        'DTSTAMP:${_stamp(now.toUtc())}',
        'DTSTART:${_stamp(at(it.bell.startMinutes))}',
        'DTEND:${_stamp(at(it.bell.endMinutes))}',
        'SUMMARY:${icsEscape('$kind: ${it.lesson.subject}')}',
        if (roomsLabel(it.lesson) != noRoomLabel) 'LOCATION:${icsEscape('ДонНТУ, ауд. ${roomsLabel(it.lesson)}')}',
        if (it.lesson.teachers.isNotEmpty) 'DESCRIPTION:${icsEscape(teachersLabel(it.lesson, names))}',
        if (alarmMinutes > 0) ...['BEGIN:VALARM', 'ACTION:DISPLAY', 'DESCRIPTION:${icsEscape(it.lesson.subject)}', 'TRIGGER:-PT${alarmMinutes}M', 'END:VALARM'],
        'END:VEVENT',
      ]);
    }
  }
  lines.add('END:VCALENDAR');
  return '${lines.map(icsFold).join('\r\n')}\r\n';
}

typedef CalendarEvent = ({String date, String title, String detail, int? start});

String icsEvents({required String name, required List<CalendarEvent> events, required DateTime now}) {
  final lines = <String>['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//Мой ДонНТУ//События//RU', 'CALSCALE:GREGORIAN', 'METHOD:PUBLISH', 'X-WR-CALNAME:${icsEscape(name)}'];
  for (final e in events) {
    final day = parseYmd(e.date)!;
    final uid = base64Url.encode(utf8.encode(e.title)).replaceAll('=', '');
    lines.addAll([
      'BEGIN:VEVENT',
      'UID:${e.date}-$uid@mydonntu.ru',
      'DTSTAMP:${_stamp(now.toUtc())}',
      if (e.start case final start?) ...[
        'DTSTART:${_stamp(day.add(Duration(minutes: start - mskOffsetMin)))}',
        'DTEND:${_stamp(day.add(Duration(minutes: start + 90 - mskOffsetMin)))}',
      ] else ...[
        'DTSTART;VALUE=DATE:${e.date.replaceAll('-', '')}',
        'DTEND;VALUE=DATE:${ymd(day.add(const Duration(days: 1))).replaceAll('-', '')}',
      ],
      'SUMMARY:${icsEscape(e.title)}',
      if (e.detail.isNotEmpty) 'DESCRIPTION:${icsEscape(e.detail)}',
      'BEGIN:VALARM',
      'ACTION:DISPLAY',
      'DESCRIPTION:${icsEscape(e.title)}',
      'TRIGGER:-P1D',
      'END:VALARM',
      'END:VEVENT',
    ]);
  }
  lines.add('END:VCALENDAR');
  return '${lines.map(icsFold).join('\r\n')}\r\n';
}

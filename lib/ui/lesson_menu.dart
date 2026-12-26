import 'package:flutter/material.dart';

import '../domain/attendance.dart';
import '../domain/schedule.dart';
import '../domain/subject_card.dart';
import '../domain/time_utils.dart';
import 'attendance_page.dart';
import 'deadline_sheet.dart';
import 'lesson_route.dart';
import 'note_sheet.dart';
import 'own_lessons_page.dart';
import 'reminder_sheet.dart';
import 'scope.dart';
import 'sheet.dart';
import 'subjects_page.dart';

String lessonText(DateTime date, DayLesson item, Map<String, String> names) => [
      item.lesson.subject,
      '${kindLabel[item.lesson.kind]}, ${dayNames[isoDay(date)].toLowerCase()}, ${formatDayDate(date)}, ${shortTime(item.bell.start)}–${shortTime(item.bell.end)}',
      if (roomsLabel(item.lesson) != noRoomLabel) 'Аудитория ${roomsLabel(item.lesson)}',
      if (item.lesson.teachers.isNotEmpty) teachersLabel(item.lesson, names),
    ].join('\n');

Future<void> showLessonMenu(BuildContext context, {required DateTime date, required DayLesson item, required String group, required int subgroup}) {
  final app = context.app;
  final now = app.clock.value;
  final subject = item.lesson.subject;
  final own = item.key.startsWith('own-');
  final started = lessonStarted(date, item, now.today, now.minute);
  final over = lessonOver(date, item, now.today, now.minute);
  return showAppSheet<void>(
    context,
    title: shownSubject(app.store.subjects.value, subject),
    subtitle: '${kindLabel[item.lesson.kind]} · ${formatDayDate(date)}, ${shortTime(item.bell.start)}',
    builder: (ctx) {
      SheetRow row(String title, VoidCallback run) => SheetRow(
            title: title,
            onTap: () {
              Navigator.of(ctx).pop();
              run();
            },
          );
      return Column(children: [
        if (started && countsAttendance(item)) ...[
          Align(alignment: Alignment.centerLeft, child: MarkRow(app: app, date: date, lesson: item, raised: true)),
          const SizedBox(height: 8),
        ],
        SheetGroup(children: [
          row('Открыть', () => openLesson(context, date: date, group: group, subgroup: subgroup, key: item.key, slot: item.num)),
          row('Дедлайн', () => showDeadlineSheet(context, lessonKey: item.key, lessonDate: ymd(date), subject: subject, kind: item.lesson.kind, due: ymd(date))),
          row('Заметка', () => showNoteSheet(context, lessonKey: item.key, lessonDate: ymd(date), subject: subject, kind: item.lesson.kind)),
          if (app.native.available && !over) row('Напомнить', () => showReminderSheet(context, date: date, lesson: item)),
          row('Отправить', () => app.sharing.text(lessonText(date, item, app.names))),
          if (own) row('Изменить', () => showOwnLessonSheet(context, id: item.key.substring(4))) else row('Имя, цвет и лабораторные', () => showSubjectSheet(context, subject)),
          if (!own) row('Скрыть предмет', () => hideSubject(context, app, subject)),
        ]),
      ]);
    },
  );
}

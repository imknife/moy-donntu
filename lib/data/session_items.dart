import '../domain/planned.dart';
import '../domain/schedule.dart';
import '../domain/time_utils.dart';
import 'schedule_model.dart';

typedef SessionItem = ({DateTime date, DayLesson lesson});

List<SessionItem> sessionItems(ScheduleModel model) {
  final dates = {for (final e in model.pkg.planned) if (sessionKinds.contains(e.kind)) e.date}.toList()..sort();
  return [
    for (final date in dates)
      if (parseYmd(date) case final day?)
        for (final it in model.items(day))
          if (sessionKinds.contains(it.lesson.kind)) (date: day, lesson: it),
  ];
}

List<SessionItem> upcomingSession(ScheduleModel model, DateTime today, int minute) =>
    [for (final x in sessionItems(model)) if (x.date.isAfter(today) || (sameDay(x.date, today) && x.lesson.bell.endMinutes > minute)) x];

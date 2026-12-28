import 'models.dart';
import 'time_utils.dart';

const _year = 'Новогодние каникулы';
const _moved = 'Перенос выходного';

const publicHolidays = <Holiday>[
  Holiday(date: '2026-09-30', name: 'День воссоединения'),
  Holiday(date: '2026-11-04', name: 'День народного единства'),
  Holiday(date: '2026-12-31', name: _year),
  Holiday(date: '2027-01-01', name: _year),
  Holiday(date: '2027-01-02', name: _year),
  Holiday(date: '2027-01-03', name: _year),
  Holiday(date: '2027-01-04', name: _year),
  Holiday(date: '2027-01-05', name: _year),
  Holiday(date: '2027-01-06', name: _year),
  Holiday(date: '2027-01-07', name: 'Рождество'),
  Holiday(date: '2027-01-08', name: _year),
  Holiday(date: '2027-02-22', name: _moved),
  Holiday(date: '2027-02-23', name: 'День защитника Отечества'),
  Holiday(date: '2027-03-08', name: 'Международный женский день'),
  Holiday(date: '2027-05-01', name: 'Праздник Весны и Труда'),
  Holiday(date: '2027-05-02', name: 'Пасха'),
  Holiday(date: '2027-05-03', name: _moved),
  Holiday(date: '2027-05-04', name: _moved),
  Holiday(date: '2027-05-09', name: 'День Победы'),
  Holiday(date: '2027-05-10', name: _moved),
  Holiday(date: '2027-05-11', name: 'День Республики'),
  Holiday(date: '2027-06-12', name: 'День России'),
  Holiday(date: '2027-06-14', name: _moved),
  Holiday(date: '2027-06-20', name: 'Троица'),
  Holiday(date: '2027-06-21', name: _moved),
  Holiday(date: '2027-09-30', name: 'День воссоединения'),
  Holiday(date: '2027-11-04', name: 'День народного единства'),
  Holiday(date: '2027-11-05', name: _moved),
  Holiday(date: '2027-12-31', name: _year),
];

List<Holiday> holidaysOf(GroupPackage pkg) => pkg.calendar?.holidays ?? publicHolidays;

typedef RestSpan = ({DateTime from, DateTime to, String name});

extension RestDays on RestSpan {
  int get days => daysBetween(from, to) + 1;
}

List<RestSpan> restSpans(List<Holiday> holidays, DateTime today) {
  final names = <DateTime, String>{for (final h in holidays) ?parseYmd(h.date): h.name};
  bool free(DateTime d) => names.containsKey(d) || isoDay(d) >= 6;
  final out = <RestSpan>[];
  for (final day in names.keys.toList()..sort()) {
    if (out.isNotEmpty && !day.isAfter(out.last.to)) continue;
    var from = day, to = day;
    while (free(addDays(from, -1))) {
      from = addDays(from, -1);
    }
    while (free(addDays(to, 1))) {
      to = addDays(to, 1);
    }
    if (to.isBefore(today)) continue;
    final titles = {for (var d = from; !d.isAfter(to); d = addDays(d, 1)) ?names[d]}..remove(_moved);
    out.add((from: from, to: to, name: titles.isEmpty ? names[day]! : titles.join(', ')));
  }
  return out;
}

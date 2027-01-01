import 'time_utils.dart';

class Desk {
  const Desk(this.icon, this.short, this.title, this.detail, {this.room = '', this.building = '', this.phones = const [], this.mail = '', this.link = '', this.linkTitle = ''});
  final String icon;
  final String short;
  final String title;
  final String detail;
  final String room;
  final String building;
  final List<String> phones;
  final String mail;
  final String link;
  final String linkTitle;

  String get place => room.isNotEmpty ? room : building;
}

const deskSections = <(String, List<Desk>)>[
  ('Учёба', [
    Desk('schedule', 'Учебный отдел', 'Учебный отдел', 'Расписание, учебные планы', room: '2.243', phones: ['+7 (856) 301-07-75'], mail: 'uchotdel@donntu.ru', link: 'https://donntu.ru/uchebnyy-otdel', linkTitle: 'Страница отдела'),
    Desk('mail', 'Заочная форма', 'Заочная форма', 'Учебный отдел', room: '2.147', phones: ['+7 (856) 301-07-51']),
    Desk('work', 'Практика', 'Группа практики', 'Учебный отдел', room: '9.401', phones: ['+7 (856) 301-09-90']),
    Desk('swap', 'Переводы', 'Восстановление и переводы', 'Восстановиться можно в течение 5 лет после отчисления', room: '1.216', phones: ['+7 (856) 301-07-80', '+7 (856) 301-08-89'], mail: 'ovp@donntu.ru', link: 'https://donntu.ru/student/otdel-vosstanovleniya-i-perevodov', linkTitle: 'Какие нужны документы'),
  ]),
  ('Студенту', [
    Desk('mind', 'Психолог', 'Психологическая служба', 'Запись по почте: ФИО и удобное время', room: '1.414', mail: 'ps_donntu@mail.ru', link: 'https://donntu.ru/psih-sluzhba', linkTitle: 'Страница службы'),
    Desk('heart', 'Профком', 'Профком студентов', 'Поддержка и льготы', room: '1.210', phones: ['+7 (856) 301-03-46'], mail: 'profkomstud@donntu.ru', link: 'https://vk.com/profkomstud_donntu', linkTitle: 'ВКонтакте'),
    Desk('work', 'Карьера', 'Центр карьеры', 'Стажировки и работа', room: '11.416', phones: ['+7 (949) 301-98-66'], mail: 'donntucareer@mail.ru', link: 'https://t.me/donntucareer', linkTitle: 'Telegram'),
    Desk('people', 'Воспитание', 'Воспитательная работа', 'Отдел по работе со студентами', room: '1.415', phones: ['+7 (856) 301-08-68'], mail: 'ovr@donntu.ru'),
    Desk('music', 'Студклуб', 'Студенческий клуб', 'Творческие коллективы', building: '8', phones: ['+7 (856) 301-09-54'], mail: '1_studclub@rambler.ru', link: 'https://donntu.ru/student/studencheskiy-klub-donntu', linkTitle: 'Страница клуба'),
    Desk('sport', 'Спортклуб', 'Спортклуб «Македон-ДонНТУ»', 'Манеж, пр. Б. Хмельницкого, 104', phones: ['+7 (856) 338-46-51'], mail: 'ssc_donntu@mail.ru', link: 'https://t.me/ssc_donntu', linkTitle: 'Telegram'),
    Desk('camera', 'Медиашкола', 'Медиашкола «Политехник»', 'Фото, видео, новости', room: '11.502', phones: ['+7 (949) 359-62-25'], link: 'https://vk.com/media_politehnic', linkTitle: 'ВКонтакте'),
    Desk('info', 'Справочная', 'Справочная и канцелярия', 'ул. Артёма, 58', building: '1', phones: ['+7 (856) 301-07-09'], link: 'https://donntu.ru/contacts', linkTitle: 'Все контакты'),
  ]),
];

Iterable<Desk> get desks => [for (final (_, list) in deskSections) ...list];

const hotline = '8 (800) 222-55-71';
const hotlineNote = 'Психологическая помощь, добавочный 2';

const libraryPhones = <(String, String)>[('Справки и продление', '+7 (856) 301-09-81'), ('Дирекция', '+7 (856) 301-03-82')];
const libraryMail = 'bibl@library.donntu.ru';
const libraryCatalogue = 'http://ec.donntu.ru';
const libraryRenew = 'http://library.donntu.ru/?p=119';
const libraryUrl = 'http://library.donntu.ru/?p=50';

DateTime cleaningDay(int year, int month, int weekday) {
  var day = DateTime.utc(year, month + 1, 0);
  while (day.weekday != weekday) {
    day = day.subtract(const Duration(days: 1));
  }
  return day;
}

String libraryHours(DateTime today, int minute, {Set<String> holidays = const {}}) {
  final day = DateTime.utc(today.year, today.month, today.day);
  bool rest(DateTime d) => d.weekday > 5 || holidays.contains(ymd(d)) || d == cleaningDay(d.year, d.month, DateTime.tuesday);
  int close(DateTime d) => libraryClose(d.weekday) * 60;
  if (!rest(day) && minute < 8 * 60) return 'Откроется в 8:00';
  if (!rest(day) && minute < close(day)) return 'Открыта до ${close(day) ~/ 60}:00';
  var next = day.add(const Duration(days: 1));
  while (rest(next)) {
    next = next.add(const Duration(days: 1));
  }
  return 'Закрыта, откроется ${next.day} ${monthsGenitive[next.month - 1]} в 8:00';
}

int libraryClose(int weekday) => switch (weekday) { 5 => 16, > 5 => 0, _ => 17 };

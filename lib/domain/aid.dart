import 'time_utils.dart';

const livingWage = 19013;
const livingWageYear = 2027;
const livingWageUrl = 'https://sfr.gov.ru/grazhdanam/spravochnaya_informaciya/prozhitochniy_minimum_deti';
const aidUrl = 'https://donntu.ru/sites/default/files/documents/sveden/prikaz%E2%84%96125-07_ot_03.09.2026_prilogenie.pdf';

enum AidRate {
  event('По событию'),
  semester('Раз в семестр'),
  year('Раз в год');

  const AidRate(this.title);
  final String title;
}

class AidGround {
  const AidGround(this.id, this.icon, this.short, this.title, this.halves, this.rate, this.papers, [this.note = '']);
  final int id;
  final String icon;
  final String short;
  final String title;
  final int halves;
  final AidRate rate;
  final List<String> papers;
  final String note;

  int get limit => livingWage * halves ~/ 2;
}

const aidGrounds = <AidGround>[
  AidGround(1, 'heart', 'Потеря близкого', 'Смерть близкого родственника', 6, AidRate.event, ['Копии документов о родстве', 'Копия свидетельства о смерти'], 'Если это случилось уже во время учёбы'),
  AidGround(2, 'baby', 'Родился ребёнок', 'Рождение ребёнка', 6, AidRate.event, ['Копия свидетельства о рождении']),
  AidGround(3, 'fire', 'Пожар, кража, авария', 'Пожар, кража, авария, стихия', 6, AidRate.event, ['Копия акта, справки или постановления о происшествии']),
  AidGround(4, 'health', 'Лечение, операция', 'Дорогое лечение или операция', 6, AidRate.event, ['Копия справки или больничного', 'Чеки на лекарства и процедуры', 'Акт об оказании платных услуг', 'Копия договора, если он есть'], 'Своё или ребёнка'),
  AidGround(5, 'rings', 'Брак', 'Брак', 4, AidRate.event, ['Копия свидетельства о браке', 'Справка об учёбе супруга, если он в другом вузе']),
  AidGround(6, 'baby', 'Декрет', 'Отпуск по беременности и родам', 4, AidRate.event, ['Медицинские документы']),
  AidGround(7, 'access', 'Сирота, инвалид, ОВЗ', 'Сироты, инвалиды, студенты с ОВЗ', 4, AidRate.semester, ['Копия справки о категории', 'Копии документов о родителях'], 'Сироты и без попечения родителей, дети-инвалиды, инвалиды I и II группы'),
  AidGround(13, 'people', 'Многодетная семья', 'Многодетная семья', 4, AidRate.semester, ['Копия удостоверения многодетной семьи', 'Справка об обучении детей']),
  AidGround(17, 'baby', 'Есть свои дети', 'Есть свои дети', 4, AidRate.semester, ['Копия свидетельства о рождении ребёнка']),
  AidGround(9, 'shield', 'Инвалидность после СВО', 'Инвалидность после травмы на СВО', 4, AidRate.semester, ['Копия справки об инвалидности', 'Копия заключения военно-врачебной комиссии']),
  AidGround(14, 'user', 'Неполная семья', 'Неполная семья', 3, AidRate.semester, ['Копия свидетельства о рождении', 'Удостоверение одинокой матери, решение суда, свидетельство о смерти или справка ЗАГС № 25']),
  AidGround(19, 'coins', 'Малоимущая семья', 'Малоимущая семья или социальная помощь', 3, AidRate.semester, ['Копия документа о назначении помощи', 'Копия справки о малоимущей семье']),
  AidGround(15, 'access', 'Родитель инвалид', 'Родитель инвалид I или II группы', 2, AidRate.semester, ['Копия справки об инвалидности', 'Копия свидетельства о рождении']),
  AidGround(16, 'people', 'Родители пенсионеры', 'Родители пенсионеры по возрасту', 2, AidRate.semester, ['Копии пенсионных удостоверений', 'Справка, что оба не работают', 'Выписка из лицевого счёта в Социальном фонде', 'Копия свидетельства о рождении']),
  AidGround(18, 'health', 'Долгая болезнь близкого', 'Долгая болезнь родителя или супруга', 2, AidRate.semester, ['Копия справки о болезни', 'Копии документов о родстве или браке'], 'Родители, супруг или опекун'),
  AidGround(20, 'sport', 'Сборная университета', 'Член сборной университета', 2, AidRate.semester, ['Ходатайство декана, заведующего кафедрой физвоспитания и тренера']),
  AidGround(8, 'medal', 'Родитель Герой РФ', 'Родитель Герой РФ или с тремя орденами Мужества', 4, AidRate.year, ['Копии документов о статусе и родстве']),
  AidGround(10, 'shield', 'Участник СВО', 'Участник СВО', 4, AidRate.year, ['Копия документа об участии']),
  AidGround(11, 'drop', 'Донор крови', 'Донор крови', 4, AidRate.year, ['Копии документов о сдаче крови'], 'От трёх донаций в год'),
  AidGround(12, 'shield', 'Родитель на СВО', 'Родитель участник СВО', 3, AidRate.year, ['Документы об участии', 'Копия свидетельства о рождении']),
];

AidGround? aidGround(int id) => aidGrounds.where((g) => g.id == id).firstOrNull;

const _windows = [((3, 1), (3, 15)), ((6, 1), (6, 15)), ((9, 1), (9, 15)), ((11, 20), (12, 10))];

({DateTime from, DateTime to}) aidWindow(DateTime today) {
  for (final year in [today.year, today.year + 1]) {
    for (final ((fromMonth, fromDay), (toMonth, toDay)) in _windows) {
      final to = DateTime.utc(year, toMonth, toDay);
      if (!to.isBefore(DateTime.utc(today.year, today.month, today.day))) return (from: DateTime.utc(year, fromMonth, fromDay), to: to);
    }
  }
  throw StateError('unreachable');
}

String spanLabel(DateTime from, DateTime to) => from.month == to.month ? '${from.day}–${to.day} ${monthsGenitive[to.month - 1]}' : '${from.day} ${monthsGenitive[from.month - 1]} – ${to.day} ${monthsGenitive[to.month - 1]}';

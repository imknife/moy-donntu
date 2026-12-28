import 'time_utils.dart';

enum BadgeTier { common, rare, epic, legendary }

const badgeTierLabel = {BadgeTier.common: 'Обычный', BadgeTier.rare: 'Редкий', BadgeTier.epic: 'Эпический', BadgeTier.legendary: 'Легендарный'};

class Visits {
  const Visits({this.last = '', this.streak = 0, this.best = 0, this.total = 0});
  final String last;
  final int streak;
  final int best;
  final int total;

  Visits on(DateTime today) {
    final day = ymd(today);
    if (last.compareTo(day) >= 0) return this;
    final before = parseYmd(last);
    final next = before != null && daysBetween(before, today) == 1 ? streak + 1 : 1;
    return Visits(last: day, streak: next, best: next > best ? next : best, total: total + 1);
  }

  factory Visits.fromJson(Map<String, dynamic> j) => Visits(
        last: j['last'] as String? ?? '',
        streak: (j['streak'] as num?)?.toInt() ?? 0,
        best: (j['best'] as num?)?.toInt() ?? 0,
        total: (j['total'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {'last': last, 'streak': streak, 'best': best, 'total': total};
}

class BadgeFacts {
  const BadgeFacts({
    this.notes = 0,
    this.deadlinesDone = 0,
    this.topicsDone = 0,
    this.examsReady = 0,
    this.saved = 0,
    this.ownLessons = 0,
    this.bestStreak = 0,
    this.held = 0,
    this.missed = 0,
    this.giftsNewYear = 0,
    this.giftsWinter = 0,
    this.giftsSpring = 0,
    this.found = 0,
    this.outfits = 0,
    this.pats = 0,
  });
  final int notes;
  final int deadlinesDone;
  final int topicsDone;
  final int examsReady;
  final int saved;
  final int ownLessons;
  final int bestStreak;
  final int held;
  final int missed;
  final int giftsNewYear;
  final int giftsWinter;
  final int giftsSpring;
  final int found;
  final int outfits;
  final int pats;
}

class Badge {
  const Badge({required this.id, required this.art, required this.title, required this.goal, required this.tier, required this.target, required this.value, this.seasonal = false});
  final String id;
  final String art;
  final String title;
  final String goal;
  final BadgeTier tier;
  final int target;
  final int value;
  final bool seasonal;

  bool get earned => value >= target;

  double get progress => (value / target).clamp(0.0, 1.0);
}

List<Badge> badgesFor(BadgeFacts f) => [
      Badge(id: 'note-1', art: 'notebook', title: 'Первая заметка', goal: 'Записать заметку', tier: BadgeTier.common, target: 1, value: f.notes),
      Badge(id: 'note-25', art: 'quill', title: 'Летописец', goal: '25 заметок', tier: BadgeTier.rare, target: 25, value: f.notes),
      Badge(id: 'deadline-1', art: 'flag', title: 'Сдано', goal: 'Закрыть дедлайн', tier: BadgeTier.common, target: 1, value: f.deadlinesDone),
      Badge(id: 'deadline-10', art: 'clock', title: 'Без хвостов', goal: '10 закрытых дедлайнов', tier: BadgeTier.rare, target: 10, value: f.deadlinesDone),
      Badge(id: 'deadline-40', art: 'rocket', title: 'Машина сдачи', goal: '40 закрытых дедлайнов', tier: BadgeTier.epic, target: 40, value: f.deadlinesDone),
      Badge(id: 'topic-10', art: 'flame', title: 'Разогрев', goal: '10 выученных тем', tier: BadgeTier.common, target: 10, value: f.topicsDone),
      Badge(id: 'topic-60', art: 'cards', title: 'Знает билеты', goal: '60 выученных тем', tier: BadgeTier.epic, target: 60, value: f.topicsDone),
      Badge(id: 'exam-1', art: 'cap', title: 'Готов к экзамену', goal: 'Выучить все темы предмета', tier: BadgeTier.rare, target: 1, value: f.examsReady),
      Badge(id: 'exam-5', art: 'trophy', title: 'Сессия покорена', goal: 'Все темы пяти предметов', tier: BadgeTier.legendary, target: 5, value: f.examsReady),
      Badge(id: 'saved-3', art: 'compass', title: 'Разведчик', goal: '3 сохранённых расписания', tier: BadgeTier.common, target: 3, value: f.saved),
      Badge(id: 'own-1', art: 'calendar', title: 'Своё расписание', goal: 'Добавить своё занятие', tier: BadgeTier.common, target: 1, value: f.ownLessons),
      Badge(id: 'streak-7', art: 'sun', title: 'Неделя подряд', goal: '7 дней подряд в приложении', tier: BadgeTier.rare, target: 7, value: f.bestStreak),
      Badge(id: 'streak-30', art: 'comet', title: 'Месяц подряд', goal: '30 дней подряд в приложении', tier: BadgeTier.legendary, target: 30, value: f.bestStreak),
      Badge(id: 'pet-10', art: 'fox', title: 'Друг лисёнка', goal: 'Погладить лисёнка 10 раз', tier: BadgeTier.common, target: 10, value: f.pats, seasonal: true),
      Badge(id: 'new-year-1', art: 'gift', title: 'Первый подарок', goal: 'Открыть новогодний подарок', tier: BadgeTier.common, target: 1, value: f.giftsNewYear, seasonal: true),
      Badge(id: 'new-year-5', art: 'tree', title: 'Под ёлкой', goal: '5 новогодних подарков', tier: BadgeTier.rare, target: 5, value: f.giftsNewYear, seasonal: true),
      Badge(id: 'winter-3', art: 'snowflake', title: 'Тёплая зима', goal: '3 зимних подарка', tier: BadgeTier.common, target: 3, value: f.giftsWinter, seasonal: true),
      Badge(id: 'spring-1', art: 'snowdrop', title: 'Подснежник', goal: 'Открыть весенний подарок', tier: BadgeTier.common, target: 1, value: f.giftsSpring, seasonal: true),
      Badge(id: 'spring-5', art: 'tulip', title: 'В цвету', goal: '5 весенних подарков', tier: BadgeTier.rare, target: 5, value: f.giftsSpring, seasonal: true),
      Badge(id: 'outfit-3', art: 'antlers', title: 'Модник', goal: '3 наряда для лисёнка', tier: BadgeTier.epic, target: 3, value: f.outfits, seasonal: true),
      Badge(id: 'found-18', art: 'chest', title: 'Коллекционер', goal: '18 находок в коллекции', tier: BadgeTier.legendary, target: 18, value: f.found, seasonal: true),
    ];

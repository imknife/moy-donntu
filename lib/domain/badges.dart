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
  const BadgeFacts({this.notes = 0, this.deadlinesDone = 0, this.topicsDone = 0, this.examsReady = 0, this.saved = 0, this.ownLessons = 0, this.bestStreak = 0, this.held = 0, this.missed = 0});
  final int notes;
  final int deadlinesDone;
  final int topicsDone;
  final int examsReady;
  final int saved;
  final int ownLessons;
  final int bestStreak;
  final int held;
  final int missed;
}

class Badge {
  const Badge({required this.id, required this.icon, required this.title, required this.goal, required this.tier, required this.target, required this.value});
  final String id;
  final String icon;
  final String title;
  final String goal;
  final BadgeTier tier;
  final int target;
  final int value;

  bool get earned => value >= target;

  double get progress => (value / target).clamp(0.0, 1.0);
}

List<Badge> badgesFor(BadgeFacts f) => [
      Badge(id: 'note-1', icon: 'note', title: 'Первая заметка', goal: 'Записать заметку', tier: BadgeTier.common, target: 1, value: f.notes),
      Badge(id: 'note-25', icon: 'note', title: 'Летописец', goal: '25 заметок', tier: BadgeTier.rare, target: 25, value: f.notes),
      Badge(id: 'deadline-1', icon: 'deadline', title: 'Сдано', goal: 'Закрыть дедлайн', tier: BadgeTier.common, target: 1, value: f.deadlinesDone),
      Badge(id: 'deadline-10', icon: 'deadline', title: 'Без хвостов', goal: '10 закрытых дедлайнов', tier: BadgeTier.rare, target: 10, value: f.deadlinesDone),
      Badge(id: 'deadline-40', icon: 'deadline', title: 'Машина сдачи', goal: '40 закрытых дедлайнов', tier: BadgeTier.epic, target: 40, value: f.deadlinesDone),
      Badge(id: 'topic-10', icon: 'checklist', title: 'Разогрев', goal: '10 выученных тем', tier: BadgeTier.common, target: 10, value: f.topicsDone),
      Badge(id: 'topic-60', icon: 'checklist', title: 'Знает билеты', goal: '60 выученных тем', tier: BadgeTier.epic, target: 60, value: f.topicsDone),
      Badge(id: 'exam-1', icon: 'exam', title: 'Готов к экзамену', goal: 'Выучить все темы предмета', tier: BadgeTier.rare, target: 1, value: f.examsReady),
      Badge(id: 'exam-5', icon: 'exam', title: 'Сессия покорена', goal: 'Все темы пяти предметов', tier: BadgeTier.legendary, target: 5, value: f.examsReady),
      Badge(id: 'saved-3', icon: 'star', title: 'Разведчик', goal: '3 сохранённых расписания', tier: BadgeTier.common, target: 3, value: f.saved),
      Badge(id: 'own-1', icon: 'schedule', title: 'Своё расписание', goal: 'Добавить своё занятие', tier: BadgeTier.common, target: 1, value: f.ownLessons),
      Badge(id: 'streak-7', icon: 'sun', title: 'Неделя подряд', goal: '7 дней подряд в приложении', tier: BadgeTier.rare, target: 7, value: f.bestStreak),
      Badge(id: 'streak-30', icon: 'sun', title: 'Месяц подряд', goal: '30 дней подряд в приложении', tier: BadgeTier.legendary, target: 30, value: f.bestStreak),
    ];

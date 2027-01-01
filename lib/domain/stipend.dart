const stipendGood = 3500;
const stipendBest = 6000;
const stipendPlus = 15500;
const stipendSocial = 18000;

const stipendUrl = 'https://donntu.ru/sites/default/files/documents/sveden/prikaz_%E2%84%96232-07_ot_30.12.2025_ob_ustanovl_razmerov_stipendii_s_01.01.2026.pdf';
const grantsUrl = 'https://donntu.ru/sveden/grants';

const stipends = <(int, String, String)>[
  (stipendGood, 'Академическая', 'Оценки «хорошо» и «отлично». Первокурсникам на бюджете до конца первого семестра'),
  (stipendBest, 'Академическая за отличную сессию', 'Только «отлично»'),
  (stipendPlus, 'Повышенная за достижения', 'Учёба, наука, общество, культура или спорт'),
  (stipendSocial, 'Повышенная социальная', '1 и 2 курс, нет троек и есть право на социальную'),
  (20000, 'Правительства РФ', 'По конкурсу'),
  (30000, 'Президента РФ', 'По конкурсу'),
];

const stipendHints = ['Без троек', 'Всё на «отлично»', 'Учёба, наука, спорт', '1 и 2 курс', 'Конкурс', 'Конкурс'];

int? stipendFor(Iterable<(String, int?)> rows) {
  final marks = [for (final (kind, mark) in rows) if (kind == 'exam') mark];
  final credits = [for (final (kind, mark) in rows) if (kind == 'credit') mark];
  if (marks.any((m) => m != null && m < 4) || credits.any((m) => m == 0)) return 0;
  if (marks.isEmpty || marks.contains(null) || credits.contains(null)) return null;
  return marks.every((m) => m == 5) ? stipendBest : stipendGood;
}

const budgetSpends = <(String, String)>[('food', 'Еда'), ('paid', 'Обучение'), ('road', 'Проезд'), ('phone', 'Связь и интернет'), ('study', 'Канцелярия и печать'), ('fun', 'Отдых'), ('other', 'Другое')];
const budgetIncomes = <(String, String)>[('stipend', 'Стипендия'), ('family', 'От родителей'), ('job', 'Подработка')];

({int income, int spend}) budgetTotals(Map<String, int> values, {int dorm = 0}) => (
      income: [for (final (key, _) in budgetIncomes) values[key] ?? 0].fold(0, (a, b) => a + b),
      spend: [for (final (key, _) in budgetSpends) values[key] ?? 0].fold(dorm, (a, b) => a + b),
    );

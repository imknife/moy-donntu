enum Right { separate, special, target, priority }

const rightNames = {
  Right.separate: 'Отдельная квота',
  Right.special: 'Особая квота',
  Right.target: 'Целевая квота',
  Right.priority: 'Преимущественное право',
};

const rightDetails = {
  Right.separate: 'Не меньше 10% бюджетных мест, свой конкурс',
  Right.special: 'Не меньше 10% бюджетных мест, свой конкурс',
  Right.target: 'Место от предприятия, потом работа у него',
  Right.priority: 'При равных баллах зачислят раньше других',
};

enum Paper { military, veteran, reference, unit, birth, loss, award, spouse, marriage, unmarried, status, disability, offer }

const paperNames = {
  Paper.military: 'Военный билет с записью об участии',
  Paper.veteran: 'Удостоверение ветерана боевых действий',
  Paper.reference: 'Справка по постановлению № 1354',
  Paper.unit: 'Справка из военкомата или части',
  Paper.birth: 'Свидетельство о рождении',
  Paper.loss: 'Справка о гибели, увечье или заболевании',
  Paper.award: 'Удостоверения к наградам',
  Paper.spouse: 'Документ об участии и гибели супруга',
  Paper.marriage: 'Справка ЗАГС о браке',
  Paper.unmarried: 'Справка ЗАГС, что нового брака нет',
  Paper.status: 'Документ, который подтверждает право',
  Paper.disability: 'Документ об инвалидности',
  Paper.offer: 'Предложение предприятия на «Работе в России»',
};

const serviceProof = {Paper.military, Paper.veteran, Paper.reference, Paper.unit};

class Situation {
  const Situation(this.id, this.title, this.rights, {this.any = const {}, this.papers = const [], this.noExams = false, this.home = false});
  final String id;
  final String title;
  final Set<Right> rights;
  final Set<Paper> any;
  final List<Paper> papers;
  final bool noExams;
  final bool home;
}

const situations = <Situation>[
  Situation('fighter', 'Участник СВО или боевых действий в составе ВС ДНР, НМ ЛНР', {Right.separate, Right.special, Right.priority}, any: serviceProof),
  Situation('child', 'Ребёнок участника СВО', {Right.separate}, any: serviceProof, papers: [Paper.birth]),
  Situation('loss', 'Родитель погиб на СВО', {Right.separate, Right.priority}, papers: [Paper.birth, Paper.loss], noExams: true),
  Situation('hurt', 'Родитель получил увечье или заболевание на СВО', {Right.separate}, papers: [Paper.birth, Paper.loss], noExams: true),
  Situation('hero', 'Герой РФ или кавалер трёх орденов Мужества', {Right.separate}, papers: [Paper.award], noExams: true),
  Situation('heir', 'Ребёнок Героя РФ или кавалера трёх орденов Мужества', {Right.separate}, papers: [Paper.birth, Paper.award], noExams: true),
  Situation('widow', 'Вдова или вдовец участника СВО', {Right.separate}, papers: [Paper.spouse, Paper.marriage, Paper.unmarried]),
  Situation('orphan', 'Сирота или без попечения родителей', {Right.special, Right.priority}, papers: [Paper.status], home: true),
  Situation('disabled', 'Ребёнок-инвалид, инвалид I или II группы', {Right.special, Right.priority}, papers: [Paper.disability], home: true),
  Situation('since', 'Инвалид с детства или из-за военной травмы', {Right.special}, papers: [Paper.disability]),
  Situation('veteran', 'Ветеран боевых действий', {Right.special, Right.priority}, papers: [Paper.veteran]),
  Situation('duty', 'Ребёнок погибшего военного, сотрудника МВД, МЧС, Росгвардии, прокуратуры', {Right.priority}, papers: [Paper.birth, Paper.status]),
  Situation('parent', 'До 20 лет, единственный родитель — инвалид I группы, доход ниже прожиточного минимума', {Right.priority}, papers: [Paper.status]),
  Situation('contract', 'Служба по контракту от 3 лет', {Right.priority}, papers: [Paper.status]),
  Situation('chernobyl', 'Пострадали от аварии на Чернобыльской АЭС', {Right.priority}, papers: [Paper.status]),
  Situation('target', 'Готовы учиться от предприятия', {Right.target}, papers: [Paper.offer]),
];

class QuotaPlan {
  QuotaPlan(Set<String> chosen) : cases = [for (final s in situations) if (chosen.contains(s.id)) s];
  final List<Situation> cases;

  List<Right> get rights => [for (final r in Right.values) if (cases.any((s) => s.rights.contains(r))) r];

  bool get noExams => cases.any((s) => s.noExams);

  bool get home => cases.any((s) => s.home);

  bool get anyProof => cases.any((s) => s.any.isNotEmpty);

  List<Paper> get papers => [for (final p in Paper.values) if (cases.any((s) => s.papers.contains(p))) p];

  int get needed => papers.length + (anyProof ? 1 : 0);

  int ready(Set<String> done) => papers.where((p) => done.contains('q-${p.name}')).length + (anyProof && serviceProof.any((p) => done.contains('q-${p.name}')) ? 1 : 0);
}

class QuotaPlaces {
  const QuotaPlaces(this.main, this.separate, this.special, [this.target = 0]);
  final int main;
  final int separate;
  final int special;
  final int target;

  int get total => main + separate + special + target;

  int of(Right right) => switch (right) { Right.separate => separate, Right.special => special, Right.target => target, Right.priority => main };
}

const quotaPlaces = <String, QuotaPlaces>{
  '01.03.04|ФИСП': QuotaPlaces(14, 2, 4),
  '02.03.01|ФИСТ': QuotaPlaces(21, 3, 6),
  '02.03.02|ФИСТ': QuotaPlaces(17, 3, 5),
  '05.03.03|ФННЗ': QuotaPlaces(3, 1, 1),
  '05.03.06|ФННЗ': QuotaPlaces(3, 1, 1),
  '09.03.01|ФИСП': QuotaPlaces(48, 7, 15),
  '09.03.01|ФИСТ': QuotaPlaces(15, 3, 2),
  '09.03.02|ФИСТ': QuotaPlaces(56, 8, 16),
  '09.03.03|ФИСП': QuotaPlaces(13, 2, 4, 1),
  '09.03.04|ФИСП': QuotaPlaces(80, 12, 23),
  '10.03.01|ФКИТА': QuotaPlaces(14, 2, 4),
  '11.03.01|ФКИТА': QuotaPlaces(3, 1, 1),
  '11.03.02|ФКИТА': QuotaPlaces(14, 2, 4),
  '11.03.04|ФКИТА': QuotaPlaces(5, 1, 2),
  '12.03.01|ФКИТА': QuotaPlaces(3, 1, 1),
  '13.03.01|ФМТ': QuotaPlaces(5, 2, 3, 5),
  '13.03.02|ФИЭР': QuotaPlaces(43, 7, 13, 2),
  '15.03.01|ФИМП': QuotaPlaces(6, 2, 3, 1),
  '15.03.02|ФИМП': QuotaPlaces(8, 2, 3),
  '15.03.04|ФКИТА': QuotaPlaces(10, 2, 3),
  '15.03.05|ФИМП': QuotaPlaces(10, 2, 3),
  '15.03.06|ФИМП': QuotaPlaces(10, 2, 3),
  '15.03.06|ФИЭР': QuotaPlaces(14, 2, 4),
  '18.03.01|ФННЗ': QuotaPlaces(3, 1, 1),
  '18.03.01|ФМТ': QuotaPlaces(3, 1, 1),
  '20.03.01|ФМТ': QuotaPlaces(4, 1, 2),
  '21.03.02|ФННЗ': QuotaPlaces(7, 1, 2),
  '22.03.01|ФМТ': QuotaPlaces(7, 1, 2),
  '22.03.02|ФМТ': QuotaPlaces(21, 3, 6),
  '23.03.02|ФИМП': QuotaPlaces(7, 1, 2),
  '23.03.03|ФИЭР': QuotaPlaces(10, 2, 3),
  '27.03.02|ФИМП': QuotaPlaces(4, 1, 2),
  '27.03.03|ФИСП': QuotaPlaces(3, 1, 1),
  '27.03.04|ФКИТА': QuotaPlaces(7, 1, 2),
  '27.03.05|ИЭФ': QuotaPlaces(10, 2, 3),
  '38.03.01|ИЭФ': QuotaPlaces(0, 1, 1, 3),
  '38.03.02|ИЭФ': QuotaPlaces(3, 1, 1),
  '38.03.03|ИЭФ': QuotaPlaces(3, 1, 1),
  '38.03.05|ФИСТ': QuotaPlaces(3, 1, 1),
  '21.05.01|ФННЗ': QuotaPlaces(5, 2, 3, 2),
  '21.05.02|ФННЗ': QuotaPlaces(3, 1, 1),
  '21.05.03|ФННЗ': QuotaPlaces(3, 1, 2),
  '21.05.04|ГФ': QuotaPlaces(25, 3, 7, 1),
  '21.05.04|ФННЗ': QuotaPlaces(5, 1, 2),
  '21.05.04|ФИМП': QuotaPlaces(10, 2, 3),
  '21.05.06|ФННЗ': QuotaPlaces(5, 1, 2),
};

const targetSteps = <(String, String)>[
  ('Выбрать предложение предприятия', 'Портал «Работа в России»'),
  ('Подать заявление на Госуслугах', '20 июня – 25 июля, отметить «целевое обучение»'),
  ('Участвовать в одном целевом конкурсе', 'Больше одного нельзя'),
  ('Подать согласие', 'До 1 августа, 12:00'),
  ('Заключить договор с предприятием', 'До начала учебного года'),
];

const quotaRulesUrl = 'https://donntu.ru/sites/default/files/pk2026/donntu_pravila_priema_2026_s_prilozheniyami.pdf';
const quotaLawUrl = 'https://www.consultant.ru/document/cons_doc_LAW_140174/46a162e9a1bb082c0b7a1643927c9a344c20a2ec';
const quotaFormsUrl = 'https://donntu.ru/portal-abiturientov/primernye-formy-spravok-dlya-uchastiya-v-konkurse-v-predelah-otdelnoy-kvoty';
const targetUrl = 'https://donntu.ru/portal-abiturientov/nstrukciya-po-celevomu-obucheniyu';

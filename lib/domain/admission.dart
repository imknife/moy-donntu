class Direction {
  const Direction(this.code, this.name, this.faculty, this.profiles, this.main, this.choice, this.places, this.price, {this.remote = 0});
  final String code;
  final String name;
  final String faculty;
  final List<String> profiles;
  final String main;
  final String choice;
  final int places;
  final int price;
  final int remote;

  String get id => '$code|$faculty';

  bool get specialist => code.contains('.05.');

  bool get medical => const {'21.05.02', '21.05.04', '13.03.01', '13.03.02', '23.03.02', '23.03.03'}.contains(code);

  int? score(Applicant who) {
    int? value(String key) {
      final own = who.scores[key];
      return own == null || own > 0 && own < examSubjects[key]!.$2 ? null : own;
    }

    final russian = value('r');
    final first = value(main);
    final options = [for (final key in choice.split('')) ?value(key)]..sort();
    if (russian == null || first == null || options.isEmpty) return null;
    if (russian == 0 || first == 0 || options.last == 0) return 0;
    return russian + first + options.last + who.bonus;
  }

  bool fits(Applicant who) => score(who) != null;
}

class Applicant {
  const Applicant({this.scores = const {}, this.bonus = 0, this.documents = const {}, this.picked = const [], this.done = const {}, this.rights = const {}, this.dorm = 0, this.budget = const {}});
  final Map<String, int> scores;
  final int bonus;
  final Set<int> documents;
  final List<String> picked;
  final Set<String> done;

  final Set<String> rights;
  final int dorm;
  final Map<String, int> budget;

  Applicant copyWith({Map<String, int>? scores, int? bonus, Set<int>? documents, List<String>? picked, Set<String>? done, Set<String>? rights, int? dorm, Map<String, int>? budget}) => Applicant(
        scores: scores ?? this.scores,
        bonus: (bonus ?? this.bonus).clamp(0, 10),
        documents: documents ?? this.documents,
        picked: picked ?? this.picked,
        done: done ?? this.done,
        rights: rights ?? this.rights,
        dorm: dorm ?? this.dorm,
        budget: budget ?? this.budget,
      );

  Applicant toggle(String key) => copyWith(scores: scores.containsKey(key) ? ({...scores}..remove(key)) : {...scores, key: 0});

  Applicant withScore(String key, int value) => copyWith(scores: {...scores, key: value.clamp(0, 100)});

  Applicant toggleDocument(int index) => copyWith(documents: documents.contains(index) ? ({...documents}..remove(index)) : {...documents, index});

  Applicant togglePick(String id) => copyWith(picked: picked.contains(id) ? [for (final p in picked) if (p != id) p] : [...picked, id]);

  Applicant toggleDone(String key) => copyWith(done: done.contains(key) ? ({...done}..remove(key)) : {...done, key});

  Applicant toggleRight(String id) => copyWith(rights: rights.contains(id) ? ({...rights}..remove(id)) : {...rights, id});

  Applicant withMoney(String key, int value) => copyWith(budget: value <= 0 ? ({...budget}..remove(key)) : {...budget, key: value.clamp(0, 9999999)});

  List<Direction> get chosen => [for (final id in picked) ...directions.where((d) => d.id == id)];

  factory Applicant.fromJson(Map<String, dynamic> j) => Applicant(
        scores: {
          for (final e in ((j['scores'] as Map?) ?? const {}).entries)
            if (examSubjects.containsKey(e.key)) e.key as String: (e.value as num).toInt().clamp(0, 100),
        },
        bonus: (j['bonus'] as num?)?.toInt() ?? 0,
        documents: {for (final d in (j['documents'] as List?) ?? const []) (d as num).toInt()},
        picked: ((j['picked'] as List?) ?? const []).cast<String>(),
        done: {...((j['done'] as List?) ?? const []).cast<String>()},
        rights: {...((j['rights'] as List?) ?? const []).cast<String>()},
        dorm: (j['dorm'] as num?)?.toInt() ?? 0,
        budget: {for (final e in ((j['budget'] as Map?) ?? const {}).entries) e.key as String: (e.value as num).toInt()},
      );

  Map<String, dynamic> toJson() => {'scores': scores, if (bonus > 0) 'bonus': bonus, if (documents.isNotEmpty) 'documents': [...documents], if (picked.isNotEmpty) 'picked': picked, if (done.isNotEmpty) 'done': [...done], if (rights.isNotEmpty) 'rights': [...rights], if (dorm > 0) 'dorm': dorm, if (budget.isNotEmpty) 'budget': budget};
}

const admissionYear = 2026;
const pickLimit = 5;

const examSubjects = <String, (String, int)>{
  'r': ('Русский язык', 40),
  'm': ('Математика (профиль)', 40),
  'f': ('Физика', 41),
  'i': ('Информатика', 46),
  'h': ('Химия', 40),
  's': ('Обществознание', 45),
  't': ('История', 40),
  'l': ('Иностранный язык', 40),
  'b': ('Биология', 40),
  'g': ('География', 40),
};

String examName(String key) => examSubjects[key]?.$1 ?? key;

const facultyNames = <String, String>{
  'ФИСП': 'Факультет интеллектуальных систем и программирования',
  'ФИСТ': 'Факультет информационных систем и технологий',
  'ФКИТА': 'Факультет компьютерных информационных технологий и автоматики',
  'ФИЭР': 'Факультет интеллектуальной электроэнергетики и робототехники',
  'ФИМП': 'Факультет интегрированных и мехатронных производств',
  'ФМТ': 'Факультет металлургии и теплоэнергетики',
  'ФННЗ': 'Факультет недропользования и наук о Земле',
  'ГФ': 'Горный факультет',
  'ИЭФ': 'Инженерно-экономический факультет',
};

const directions = <Direction>[
  Direction('02.03.01', 'Математика и компьютерные науки', 'ФИСТ', ['Компьютерное моделирование и дизайн'], 'm', 'if', 30, 145500),
  Direction('02.03.02', 'Фундаментальная информатика и информационные технологии', 'ФИСТ', ['Web-ориентированные информационно-аналитические системы'], 'm', 'if', 25, 145500),
  Direction('09.03.01', 'Информатика и вычислительная техника', 'ФИСТ', ['Автоматизированные системы управления'], 'm', 'if', 20, 163700),
  Direction('09.03.02', 'Информационные системы и технологии', 'ФИСТ', ['Информационные системы и технологии в технике и бизнесе', 'Информационно-аналитические системы и технологии в международной экономике', 'Информационные технологии в медиаиндустрии и дизайне'], 'm', 'if', 80, 163700),
  Direction('38.03.05', 'Бизнес-информатика', 'ФИСТ', ['ИТ-менеджмент'], 'm', 'tsi', 5, 145500),
  Direction('01.03.04', 'Прикладная математика', 'ФИСП', ['Прикладная математика и кибернетика', 'Бизнес-аналитика финансовых систем'], 'm', 'if', 20, 145500),
  Direction('09.03.01', 'Информатика и вычислительная техника', 'ФИСП', ['Компьютерная инженерия', 'Компьютерные системы цифровой экономики', 'Системное программирование'], 'm', 'if', 70, 163700, remote: 36000),
  Direction('09.03.03', 'Прикладная информатика', 'ФИСП', ['Информатика в интеллектуальных системах'], 'm', 'if', 20, 163700, remote: 36000),
  Direction('09.03.04', 'Программная инженерия', 'ФИСП', ['Инженерия программного обеспечения', 'Искусственный интеллект'], 'm', 'if', 115, 163700, remote: 36000),
  Direction('27.03.03', 'Системный анализ и управление', 'ФИСП', ['Системный анализ и управление'], 'm', 'ifh', 5, 163700),
  Direction('10.03.01', 'Информационная безопасность', 'ФКИТА', ['Техническая защита информации'], 'm', 'if', 20, 163700),
  Direction('11.03.01', 'Радиотехника', 'ФКИТА', ['Радиотехника'], 'f', 'mih', 5, 163700),
  Direction('11.03.02', 'Инфокоммуникационные технологии и системы связи', 'ФКИТА', ['Инфокоммуникационные технологии и системы связи'], 'm', 'if', 20, 163700, remote: 36000),
  Direction('11.03.04', 'Электроника и наноэлектроника', 'ФКИТА', ['Промышленная электроника'], 'f', 'mih', 8, 163700),
  Direction('12.03.01', 'Приборостроение', 'ФКИТА', ['Информационно-измерительная техника и технологии'], 'f', 'mih', 5, 163700),
  Direction('15.03.04', 'Автоматизация технологических процессов и производств', 'ФКИТА', ['Автоматизация и компьютерно-интегрированные технологии'], 'm', 'ifh', 15, 163700),
  Direction('27.03.04', 'Управление в технических системах', 'ФКИТА', ['Техническая кибернетика и информатика'], 'm', 'ifh', 10, 163700),
  Direction('13.03.02', 'Электроэнергетика и электротехника', 'ФИЭР', ['Электрические станции', 'Энергоустановки на основе возобновляемых источников энергии', 'Электроэнергетические системы и сети', 'Электроснабжение', 'Электропривод и автоматика'], 'f', 'mih', 65, 163700, remote: 36000),
  Direction('15.03.06', 'Мехатроника и робототехника', 'ФИЭР', ['Системы управления робототехническими комплексами'], 'm', 'ifh', 20, 163700),
  Direction('23.03.03', 'Эксплуатация транспортно-технологических машин и комплексов', 'ФИЭР', ['Электропривод и электрооборудование транспортных средств. Электромобиль'], 'm', 'ifh', 15, 163700),
  Direction('15.03.01', 'Машиностроение', 'ФИМП', ['Аддитивные и интегрированные технологии и производства'], 'm', 'ifh', 12, 163700, remote: 36000),
  Direction('15.03.02', 'Технологические машины и оборудование', 'ФИМП', ['Гидравлические машины, гидроприводы и гидропневмоавтоматика', 'Инжиниринг и технический менеджмент металлургического оборудования'], 'm', 'ifh', 13, 163700, remote: 36000),
  Direction('15.03.05', 'Конструкторско-технологическое обеспечение машиностроительных производств', 'ФИМП', ['Информационные технологии машиностроения'], 'm', 'ifh', 15, 163700, remote: 36000),
  Direction('15.03.06', 'Мехатроника и робототехника', 'ФИМП', ['Робототехника и гибкие производственные системы'], 'm', 'ifh', 15, 163700, remote: 36000),
  Direction('23.03.02', 'Наземные транспортно-технологические комплексы', 'ФИМП', ['Компьютерный инжиниринг транспортных логистических систем'], 'm', 'ifh', 10, 163700),
  Direction('27.03.02', 'Управление качеством', 'ФИМП', ['Менеджмент качества'], 'm', 'ifh', 7, 163700, remote: 36000),
  Direction('13.03.01', 'Теплоэнергетика и теплотехника', 'ФМТ', ['Теплоэнергетика', 'Тепловые электрические станции', 'Энергетический менеджмент'], 'f', 'mih', 15, 163700, remote: 36000),
  Direction('18.03.01', 'Химическая технология', 'ФМТ', ['Химическая технология природных энергоносителей и углеродных материалов'], 'h', 'mif', 5, 163700),
  Direction('20.03.01', 'Техносферная безопасность', 'ФМТ', ['Инженерная защита окружающей среды'], 'm', 'hif', 7, 163700),
  Direction('22.03.01', 'Материаловедение и технологии материалов', 'ФМТ', ['Прикладное материаловедение'], 'm', 'fih', 10, 163700),
  Direction('22.03.02', 'Металлургия', 'ФМТ', ['Обработка металлов давлением', 'Промышленная теплотехника'], 'm', 'fih', 30, 163700, remote: 36000),
  Direction('05.03.03', 'Картография и геоинформатика', 'ФННЗ', ['Геоинформатика'], 'm', 'gbif', 5, 163700),
  Direction('05.03.06', 'Экология и природопользование', 'ФННЗ', ['Управление природопользованием'], 'm', 'gbhif', 5, 163700),
  Direction('18.03.01', 'Химическая технология', 'ФННЗ', ['Химическая технология химико-фармацевтических препаратов и косметических средств'], 'h', 'mif', 5, 163700),
  Direction('21.03.02', 'Землеустройство и кадастры', 'ФННЗ', ['Кадастр недвижимости'], 'm', 'gifh', 10, 193000),
  Direction('21.05.01', 'Прикладная геодезия', 'ФННЗ', ['Геодезия'], 'm', 'gfhi', 12, 193000),
  Direction('21.05.02', 'Прикладная геология', 'ФННЗ', ['Геологическая съёмка, поиски и разведка месторождений твёрдых полезных ископаемых'], 'm', 'gfhi', 5, 193000),
  Direction('21.05.03', 'Технология геологической разведки', 'ФННЗ', ['Технология и техника разведки месторождений полезных ископаемых'], 'm', 'gfhi', 6, 193000),
  Direction('21.05.04', 'Горное дело', 'ФННЗ', ['Маркшейдерское дело'], 'm', 'gfhi', 8, 193000),
  Direction('21.05.06', 'Нефтегазовые техника и технологии', 'ФННЗ', ['Технология бурения нефтяных и газовых скважин'], 'm', 'gfhi', 8, 193000),
  Direction('21.05.04', 'Горное дело', 'ГФ', ['Подземная разработка пластовых месторождений', 'Технологическая безопасность и горноспасательное дело', 'Шахтное и подземное строительство', 'Взрывное дело', 'Обогащение полезных ископаемых', 'Открытые горные работы'], 'm', 'gfhi', 36, 193000, remote: 36000),
  Direction('21.05.04', 'Горное дело', 'ФИМП', ['Горные машины и оборудование', 'Транспортные системы горного производства'], 'm', 'gfhi', 15, 193000, remote: 36000),
  Direction('27.03.05', 'Инноватика', 'ИЭФ', ['Управление инновационной деятельностью'], 'm', 'ifh', 15, 163700),
  Direction('38.03.01', 'Экономика', 'ИЭФ', ['Экономика предприятия промышленности', 'Международный бизнес в производственной сфере', 'Финансы и учет в цифровой экономике промышленности'], 'm', 'tslig', 5, 145500),
  Direction('38.03.02', 'Менеджмент', 'ИЭФ', ['Правовое и экономическое обеспечение промышленных предприятий', 'Промышленный маркетинг', 'Менеджмент внешнеэкономической деятельности промышленных предприятий'], 'm', 'tsli', 5, 145500),
  Direction('38.03.03', 'Управление персоналом', 'ИЭФ', ['Управление персоналом и экономика труда'], 'm', 'tsli', 5, 145500),
  Direction('38.03.04', 'Государственное и муниципальное управление', 'ИЭФ', ['Государственная и муниципальная служба'], 't', 'msl', 0, 145500),
];

const admissionDocuments = [
  'Паспорт или другой документ, удостоверяющий личность',
  'Аттестат или диплом с приложением',
  'СНИЛС, если есть',
  'Согласие на обработку персональных данных',
  'Медицинская справка для направлений из приложения 10',
  'Результаты ЕГЭ, если есть',
  'Документы об особых правах, если есть',
  'Подтверждения достижений, если есть',
];

typedef AdmissionStep = ({String when, String title});

const budgetSteps = <AdmissionStep>[
  (when: '20 июня – 25 июля', title: 'Заявления по результатам ЕГЭ'),
  (when: '20 июня – 20 июля', title: 'Заявления на внутренние экзамены'),
  (when: '16 – 25 июля', title: 'Внутренние экзамены'),
  (when: 'до 1 августа, 12:00', title: 'Согласие, приоритетный этап'),
  (when: '3 августа', title: 'Приказ, приоритетный этап'),
  (when: 'до 5 августа, 12:00', title: 'Согласие, основной этап'),
  (when: '7 августа', title: 'Приказ, основной этап'),
  (when: '12 – 21 августа', title: 'Дополнительный приём по ЕГЭ'),
];

const paidSteps = <AdmissionStep>[
  (when: '20 июня – 21 августа', title: 'Заявления по результатам ЕГЭ'),
  (when: '20 июня – 17 августа', title: 'Заявления на внутренние экзамены'),
  (when: 'до 28 августа, 12:00', title: 'Договор об образовании'),
  (when: '29 августа', title: 'Приказ о зачислении'),
];

typedef AdmissionEvent = ({String date, String title, String detail});

const _hall = 'Очно, 11:00, актовый зал 9-го корпуса';
const _online = 'Онлайн, 11:00';

const openDays = <AdmissionEvent>[
  (date: '2027-01-30', title: 'Все факультеты', detail: _hall),
  (date: '2027-02-13', title: 'ФМТ и ФИЭР', detail: _online),
  (date: '2027-02-27', title: 'Все факультеты', detail: _hall),
  (date: '2027-03-13', title: 'ФКИТА и ФИМП', detail: _online),
  (date: '2027-03-27', title: 'Все факультеты', detail: _hall),
  (date: '2027-04-17', title: 'ФИСТ и ИЭФ', detail: _online),
  (date: '2027-04-24', title: 'Все факультеты', detail: _hall),
  (date: '2027-05-15', title: 'ФИСП и заочный факультет', detail: _online),
  (date: '2027-05-29', title: 'Все факультеты', detail: _hall),
];

const olympiads = <AdmissionEvent>[
  (date: '2027-02-06', title: 'Химия и география', detail: '1-й этап'),
  (date: '2027-02-13', title: 'Русский язык', detail: '1-й этап'),
  (date: '2027-03-06', title: 'Инженерная олимпиада по физике', detail: '1-й этап'),
  (date: '2027-03-13', title: 'Математика', detail: '1-й этап'),
  (date: '2027-03-20', title: 'Химия и география', detail: '2-й этап'),
  (date: '2027-04-03', title: 'Информатика', detail: '1-й этап'),
  (date: '2027-04-10', title: 'Инженерная олимпиада по физике', detail: '2-й этап'),
  (date: '2027-04-17', title: 'Русский язык', detail: '2-й этап'),
  (date: '2027-05-15', title: 'Математика', detail: '2-й этап'),
  (date: '2027-05-22', title: 'Информатика', detail: '2-й этап'),
];

const achievements = <(String, String)>[
  ('Золотая медаль', '10'),
  ('Серебряная медаль, аттестат или диплом с отличием', '8'),
  ('Военная служба', '5'),
  ('Волонтёрство от 100 часов в год, за каждый год', '1–4'),
  ('Региональный этап всероссийской олимпиады', '2–3'),
  ('Движение Первых', '1–3'),
  ('Олимпиады ДонНТУ от 60 баллов', '1–3'),
  ('Знак ГТО', '1–3'),
];

typedef FacultyContact = ({List<String> phones, String mail});

const facultyContacts = <String, FacultyContact>{
  'ФИСП': (phones: ['+7 (949) 001-03-04', '+7 (949) 009-03-04'], mail: 'fisp_priem@donntu.ru'),
  'ФИСТ': (phones: ['+7 (949) 332-13-04', '+7 (949) 334-91-51'], mail: 'fist_priem@donntu.ru'),
  'ФКИТА': (phones: ['+7 (949) 317-21-47', '+7 (949) 401-85-06', '+7 (949) 323-26-15'], mail: 'fkita_priem@donntu.ru'),
  'ФИЭР': (phones: ['+7 (949) 352-13-76', '+7 (949) 360-17-84'], mail: 'fier_priem@donntu.ru'),
  'ФИМП': (phones: ['+7 (949) 510-90-74'], mail: 'fimp_priem@donntu.ru'),
  'ФМТ': (phones: ['+7 (949) 334-92-14', '+7 (949) 321-50-15'], mail: 'fmt_priem@donntu.ru'),
  'ФННЗ': (phones: ['+7 (949) 345-71-91', '+7 (949) 729-95-45'], mail: 'fnnz_priem@donntu.ru'),
  'ГФ': (phones: ['+7 (949) 334-89-36', '+7 (949) 334-54-75', '+7 (949) 323-80-26'], mail: 'gf_priem@donntu.ru'),
  'ИЭФ': (phones: ['+7 (949) 494-78-21', '+7 (949) 333-62-86', '+7 (949) 370-93-12', '+7 (949) 361-83-94'], mail: 'ief_priem@donntu.ru'),
};

const officePhones = ['+7 (949) 352-85-18', '+7 (856) 301-08-89', '+7 (856) 304-01-08'];
const officeMail = 'pk@donntu.ru';
const officePlace = 'ул. Артёма, 58, комната 212';

class Dorm {
  const Dorm(this.number, this.spring, this.autumn, {this.address = '', this.phone = '', this.parts = const [], this.note = ''});
  final int number;
  final int spring;
  final int autumn;
  final String address;
  final String phone;
  final List<(String, int)> parts;
  final String note;

  String get title => 'Общежитие № $number';

  String get map => 'https://yandex.ru/maps/?text=${Uri.encodeComponent('Донецк, $address')}';
}

const tariffEnd = '2026-12-31';

const tariffUrl = 'https://donntu.ru/sites/default/files/documents/sveden/prikaz_%E2%84%96294-12_%D0%BE%D1%82_28.11.2025_ob_ustanovlenii_rzmera_plati_za_progevanit_v_objegitii_dlya_obychauchihsya_%D1%81_01.01.26.pdf';
const dormRulesUrl = 'https://donntu.ru/sites/default/files/documents/sveden/polozhenie_o_studgorodke.pdf';
const dormContractUrl = 'https://donntu.ru/sites/default/files/documents/sveden/dogovor_nayma_zhilogo_pomeshcheniya_v_obshchezhitii_fgbou_vo_donntu.pdf';
const dormAboutUrl = 'https://donntu.ru/portal-abiturientov/obshchezhitie-tvoy-dom-rodnoy';

const dorms = <Dorm>[
  Dorm(2, 17641, 19383),
  Dorm(3, 24963, 27176),
  Dorm(5, 16253, 17569, address: 'ул. Челюскинцев, 186а', phone: '+7 (856) 338-48-11'),
  Dorm(8, 20272, 21699, address: 'пр. Б. Хмельницкого, 100', phone: '+7 (856) 338-00-90'),
  Dorm(
    9,
    20456,
    21856,
    address: 'ул. Челюскинцев, 184а',
    phone: '+7 (856) 338-46-48',
    note: '792 места, лифты, пандус',
    parts: [('Электричество', 9979), ('Отопление', 5307), ('Наём', 4963), ('Вода', 1298), ('Газ', 309)],
  ),
];

Dorm? dormOf(int? number) {
  for (final d in dorms) {
    if (d.number == number) return d;
  }
  return null;
}

String kopecks(int value) {
  final rest = value % 100;
  final whole = '${value ~/ 100}';
  final out = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) out.write('\u00a0');
    out.write(whole[i]);
  }
  return rest == 0 ? '$out\u00a0₽' : '$out,${'$rest'.padLeft(2, '0')}\u00a0₽';
}

const dormStart = 6 * 60;
const dormNight = 23 * 60;
const guestFrom = 16 * 60;
const guestTo = 22 * 60;

({String title, String value}) dormNow(int minute) => (
      title: minute >= dormStart && minute < dormNight ? 'Вход свободный до 23:00' : 'Вход с записью в журнале до 6:00',
      value: minute >= guestFrom && minute < guestTo ? 'Гости до 22:00' : (minute < guestFrom && minute >= dormStart ? 'Гости с 16:00 до 22:00' : 'Гостей сейчас не пускают'),
    );

const settling = <(String, String, String)>[
  ('d-ask', 'Подать заявление на место', 'Места распределяют факультет и профком'),
  ('d-deal', 'Подписать договор найма', 'На весь срок обучения'),
  ('d-order', 'Получить ордер у коменданта', 'Без него не заселят'),
  ('d-passport', 'Оформить регистрацию', 'Паспортный стол ДонНТУ, лично'),
  ('d-tear', 'Вернуть коменданту отрывную часть ордера', ''),
  ('d-safe', 'Пройти инструктаж', 'Пожар, электричество, газ'),
  ('d-room', 'Получить пропуск, инвентарь и бельё', ''),
  ('d-pay', 'Оплатить проживание', ''),
];

const dormHours = <(String, String)>[
  ('Свободный вход по пропуску', '6:00–23:00'),
  ('Вход с записью в журнале', '23:00–6:00'),
  ('Гости с паспортом', '16:00–22:00'),
  ('Тишина', '23:00–6:00'),
];

const dormBans = <String>[
  'Обогреватели и плитки в комнате',
  'Курение, алкоголь, оружие',
  'Животные',
  'Свой замок без запасного ключа у коменданта',
  'Переезд в другую комнату без разрешения',
  'Гости после 22:00 без письменного разрешения',
];

const dormFacts = <(String, String)>[
  ('Живут бесплатно', 'Сироты, инвалиды I и II групп и другие льготники, по заявлению'),
  ('Уехали дольше чем на 5 дней', 'Коммунальную часть пересчитают по заявлению и документам'),
  ('Новый учебный год', 'Заселение оформляют заново в паспортном столе'),
  ('Другая комната', 'Решает комендант, другое общежитие — директор студгородка'),
  ('Выселение', 'Сдать инвентарь, ключи и пропуск за 10 дней'),
];

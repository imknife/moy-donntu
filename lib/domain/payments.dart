typedef PayWay = ({String bank, String title, String url, List<int> code});

const sberDorm = (
  bank: 'Сбербанк',
  title: 'Общежитие',
  url: 'http://sberbank.com/sms/shpa/?cs=1974946460980',
  code: [0x1fd41447f, 0x105e1a041, 0x17560cd5d, 0x174920c5d, 0x1755e555d, 0x1045c9a41, 0x1fd55557f, 0x983100, 0x13f07b397, 0x1b81726be, 0x4c47cbdd, 0x12b25b526, 0x8dcfdec0, 0x12012b04, 0x1be49c59c, 0xc13e2185, 0x11ccc73f0, 0x178da6c57, 0x13cdb234f, 0x2b14ebbc, 0xe7a6188a, 0x1519ddf90, 0x176df0767, 0x1490d847d, 0x1b59233f0, 0x1eb0314, 0x1fdbf7f54, 0x1056d2316, 0x175ecfbf1, 0x175a09185, 0x174a555b3, 0x104a30657, 0x1fd1981a8],
);

const sberStudy = (
  bank: 'Сбербанк',
  title: 'Обучение',
  url: 'http://sberbank.com/sms/shpa/?cs=1956948727050',
  code: [0x1fc414c7f, 0x1056d9441, 0x175e9ed5d, 0x175d20c5d, 0x1742ac75d, 0x1041d1d41, 0x1fd55557f, 0x1a40100, 0x1054e95ce, 0xa89726be, 0x195235994, 0x123c4333e, 0xb5dfdec0, 0x9a4d1bc7, 0x12c10e00e, 0xc30e2285, 0x157c8e1b9, 0x16033ea4f, 0x3c5f238f, 0x16850db3f, 0x1443f3c18, 0x19b9ddf90, 0x17edb953e, 0x1316c0365, 0x1f59233f0, 0x1e73317, 0x1fc725b56, 0x104a12316, 0x1744c69f8, 0x174a5179d, 0x174b555b7, 0x1049f3694, 0x1fd70a5fa],
);

const psbAll = (
  bank: 'ПСБ',
  title: 'Обучение и общежитие',
  url: 'https://p.psb.ru/7d40',
  code: [0x1fc397f, 0x1055d41, 0x175255d, 0x1757b5d, 0x174805d, 0x1047541, 0x1fd557f, 0x1c100, 0x1050bce, 0xf2d21e, 0x16de68b, 0x11c209, 0x453641, 0x15287a2, 0x17db27b, 0x101266d, 0x11da1f4, 0x19910, 0x1fce151, 0x1045913, 0x174d7f7, 0x17444c3, 0x174728d, 0x104e571, 0x1fd0d09],
);

const payReceiver = 'ФГБОУ ВО «ДонНТУ», ИНН 9303013012';

const payDetails = <(String, String)>[
  ('Получатель', 'УФК по Нижегородской области, г Нижний Новгород (ФГБОУ ВО "ДонНТУ", л/с 20826НЛ5490)'),
  ('ИНН', '9303013012'),
  ('КПП', '930301001'),
  ('БИК', '012202102'),
  ('Казначейский счёт', '03214643000000013252'),
  ('Единый казначейский счёт', '40102810745370000024'),
  ('Банк', 'ОКЦ №1 ВВГУ Банка России//УФК по Нижегородской области, г Нижний Новгород'),
  ('КБК', '00000000000000000130'),
];

String payPurpose({required bool dorm, String name = '', String group = '', String number = ''}) => [
      'л/с 20826НЛ5490',
      'КБК 00000000000000000130',
      'Оплата за ${dorm ? 'общежитие' : 'обучение'} ФГБОУ ВО «ДонНТУ»',
      name.trim().isEmpty ? 'ФИО' : name.trim(),
      'ИНН',
      if (group.isNotEmpty) 'группа $group',
      if (dorm && number.trim().isNotEmpty) 'общ. № ${number.trim()}',
    ].join(', ');

const dormOffice = '+7 (856) 301-03-63';

const dorms = <({int number, String address, String phone})>[
  (number: 5, address: 'ул. Челюскинцев, 186а', phone: '+7 (856) 338-48-11'),
  (number: 8, address: 'пр. Б. Хмельницкого, 100', phone: '+7 (856) 338-00-90'),
  (number: 9, address: 'ул. Челюскинцев, 184а', phone: '+7 (856) 338-46-48'),
];

String phoneLink(String phone) => 'tel:${phone.replaceAll(RegExp(r'[^0-9+]'), '')}';

import 'time_utils.dart';

enum Season { none, newYear, winter, spring }

const seasonTitle = {Season.none: '', Season.newYear: 'Новый год', Season.winter: 'Зима', Season.spring: 'Весна'};

Season seasonOn(DateTime day) {
  final at = day.month * 100 + day.day;
  if (at >= 1215 || at <= 114) return Season.newYear;
  if (at <= 229) return Season.winter;
  if (at >= 301 && at <= 531) return Season.spring;
  return Season.none;
}

DateTime seasonLastDay(DateTime day) => switch (seasonOn(day)) {
      Season.newYear => DateTime.utc(day.month == 12 ? day.year + 1 : day.year, 1, 14),
      Season.winter => DateTime.utc(day.year, 3, 0),
      Season.spring => DateTime.utc(day.year, 5, 31),
      Season.none => DateTime.utc(day.year, 12, 14),
    };

String seasonStatus(DateTime day) {
  final season = seasonOn(day);
  final last = formatDayDate(seasonLastDay(day));
  return season == Season.none ? 'Снова с 15 декабря' : '${seasonTitle[season]} до $last';
}

enum GiftKind { outfit, color, toy }

const giftKindLabel = {GiftKind.outfit: 'Наряд', GiftKind.color: 'Цвет темы', GiftKind.toy: 'Находка'};

class SeasonGift {
  const SeasonGift(this.id, this.season, this.kind, this.title, {this.accent = 0, this.accent2 = 0});
  final String id;
  final Season season;
  final GiftKind kind;
  final String title;
  final int accent;
  final int accent2;
}

const seasonGifts = <SeasonGift>[
  SeasonGift('antlers', Season.newYear, GiftKind.outfit, 'Оленьи рожки'),
  SeasonGift('tangerine', Season.newYear, GiftKind.color, 'Мандарин', accent: 0xFFF57C00, accent2: 0xFF2E7D4F),
  SeasonGift('ball', Season.newYear, GiftKind.toy, 'Ёлочный шар'),
  SeasonGift('gingerbread', Season.newYear, GiftKind.toy, 'Пряник'),
  SeasonGift('fir', Season.newYear, GiftKind.color, 'Еловая ветка', accent: 0xFF2E7D4F, accent2: 0xFFC62839),
  SeasonGift('bow', Season.newYear, GiftKind.outfit, 'Галстук-бабочка'),
  SeasonGift('bell', Season.newYear, GiftKind.toy, 'Колокольчик'),
  SeasonGift('candy', Season.newYear, GiftKind.toy, 'Леденец'),
  SeasonGift('snowman', Season.newYear, GiftKind.toy, 'Снеговик'),
  SeasonGift('beanie', Season.winter, GiftKind.outfit, 'Шапка с помпоном'),
  SeasonGift('mitten', Season.winter, GiftKind.toy, 'Варежка'),
  SeasonGift('ice', Season.winter, GiftKind.color, 'Льдинка', accent: 0xFF0288D1, accent2: 0xFF3F5BB5),
  SeasonGift('cocoa', Season.winter, GiftKind.toy, 'Какао'),
  SeasonGift('muffs', Season.winter, GiftKind.outfit, 'Наушники'),
  SeasonGift('snowflake', Season.winter, GiftKind.toy, 'Снежинка'),
  SeasonGift('snowdrop', Season.spring, GiftKind.toy, 'Подснежник'),
  SeasonGift('wreath', Season.spring, GiftKind.outfit, 'Венок'),
  SeasonGift('tulip', Season.spring, GiftKind.color, 'Тюльпан', accent: 0xFFD81B60, accent2: 0xFF2E7D4F),
  SeasonGift('butterfly', Season.spring, GiftKind.toy, 'Бабочка'),
  SeasonGift('birdhouse', Season.spring, GiftKind.toy, 'Скворечник'),
  SeasonGift('bandana', Season.spring, GiftKind.outfit, 'Косынка'),
  SeasonGift('lilac', Season.spring, GiftKind.color, 'Сирень', accent: 0xFF7E57C2, accent2: 0xFF4E3A9A),
  SeasonGift('boat', Season.spring, GiftKind.toy, 'Кораблик'),
  SeasonGift('ladybug', Season.spring, GiftKind.toy, 'Божья коровка'),
];

SeasonGift? giftById(String id) => seasonGifts.where((g) => g.id == id).firstOrNull;

String defaultOutfit(Season season) => switch (season) {
      Season.newYear => 'santa',
      Season.winter => 'scarf',
      Season.spring => 'flower',
      Season.none => '',
    };

class SeasonLog {
  const SeasonLog({this.last = '', this.items = const [], this.opened = const {}, this.outfit = '', this.wornIn = '', this.pats = 0});
  final String last;
  final List<String> items;
  final Map<String, int> opened;
  final String outfit;
  final String wornIn;
  final int pats;

  bool giftWaits(DateTime today) => seasonOn(today) != Season.none && last.compareTo(ymd(today)) < 0;

  int openedIn(Season season) => opened[season.name] ?? 0;

  SeasonGift? nextGift(Season season) => seasonGifts.where((g) => g.season == season && !items.contains(g.id)).firstOrNull;

  String outfitFor(Season season) => wornIn == season.name && outfit.isNotEmpty ? outfit : defaultOutfit(season);

  SeasonLog open(DateTime today) {
    if (!giftWaits(today)) return this;
    final season = seasonOn(today);
    final gift = nextGift(season);
    return _with(last: ymd(today), items: gift == null ? items : [...items, gift.id], opened: {...opened, season.name: openedIn(season) + 1});
  }

  SeasonLog wear(String id, Season season) => _with(outfit: id, wornIn: season.name);

  SeasonLog pat() => _with(pats: pats + 1);

  SeasonLog _with({String? last, List<String>? items, Map<String, int>? opened, String? outfit, String? wornIn, int? pats}) => SeasonLog(
        last: last ?? this.last,
        items: items ?? this.items,
        opened: opened ?? this.opened,
        outfit: outfit ?? this.outfit,
        wornIn: wornIn ?? this.wornIn,
        pats: pats ?? this.pats,
      );

  factory SeasonLog.fromJson(Map<String, dynamic> j) {
    try {
      return SeasonLog(
        last: j['last'] as String? ?? '',
        items: [for (final id in (j['items'] as List? ?? const [])) if (giftById(id as String) != null) id],
        opened: {for (final e in ((j['opened'] as Map?) ?? const {}).entries) e.key as String: (e.value as num).toInt()},
        outfit: j['outfit'] as String? ?? '',
        wornIn: j['wornIn'] as String? ?? '',
        pats: (j['pats'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return const SeasonLog();
    }
  }

  Map<String, dynamic> toJson() => {'last': last, 'items': items, 'opened': opened, 'outfit': outfit, 'wornIn': wornIn, 'pats': pats};
}

class StudyFacts {
  const StudyFacts({this.examIn, this.examSubject = '', this.pairsBehind = 0, this.deadlinesDone = 0, this.topicsDone = 0, this.notes = 0, this.days = 0});
  final int? examIn;
  final String examSubject;
  final int pairsBehind;
  final int deadlinesDone;
  final int topicsDone;
  final int notes;
  final int days;
}

typedef GiftFact = ({String value, String label});

String _days(int n) => plural(n, 'день', 'дня', 'дней');

GiftFact _calendarFact(DateTime today) {
  switch (seasonOn(today)) {
    case Season.newYear when today.month == 12:
      final n = daysBetween(today, DateTime.utc(today.year + 1, 1, 1));
      return (value: '$n ${_days(n)}', label: 'до Нового года');
    case Season.newYear || Season.winter:
      final n = daysBetween(today, DateTime.utc(today.year, 3, 1));
      return (value: '$n ${_days(n)}', label: 'до весны');
    case Season.spring:
      final n = daysBetween(today, DateTime.utc(today.year, 6, 1));
      return (value: '$n ${_days(n)}', label: 'до лета');
    case Season.none:
      final n = daysBetween(today, DateTime.utc(today.year, 12, 15));
      return (value: '$n ${_days(n)}', label: 'до новогодних подарков');
  }
}

List<GiftFact> giftFacts(StudyFacts f, DateTime today) => [
      if (f.examIn case final n? when n >= 0 && n <= 45) (value: n == 0 ? 'Сегодня' : (n == 1 ? 'Завтра' : '$n ${_days(n)}'), label: n < 2 ? f.examSubject : 'до экзамена: ${f.examSubject}'),
      if (f.pairsBehind > 0) (value: pluralLessons(f.pairsBehind), label: 'позади в этом семестре'),
      _calendarFact(today),
      if (f.topicsDone > 0) (value: '${f.topicsDone} ${plural(f.topicsDone, 'билет', 'билета', 'билетов')}', label: 'уже выучено'),
      if (f.deadlinesDone > 0) (value: '${f.deadlinesDone} ${plural(f.deadlinesDone, 'дедлайн', 'дедлайна', 'дедлайнов')}', label: 'уже закрыто'),
      if (f.notes > 0) (value: '${f.notes} ${plural(f.notes, 'заметка', 'заметки', 'заметок')}', label: 'записано'),
      if (f.days > 1) (value: '${f.days} ${_days(f.days)}', label: 'с приложением'),
    ];

GiftFact factOfDay(StudyFacts f, DateTime today) {
  final list = giftFacts(f, today);
  return list[daysBetween(DateTime.utc(2026, 12, 15), today).abs() % list.length];
}

class SubjectCard {
  const SubjectCard({this.short = '', this.color = 0, this.hidden = false, this.extraMisses = 0, this.missLimit = 0, this.labsDone = 0, this.labsTotal = 0});
  static const empty = SubjectCard();
  final String short;
  final int color;
  final bool hidden;
  final int extraMisses;
  final int missLimit;
  final int labsDone;
  final int labsTotal;

  bool get isEmpty => short.isEmpty && color == 0 && !hidden && extraMisses == 0 && missLimit == 0 && labsDone == 0 && labsTotal == 0;

  SubjectCard copyWith({String? short, int? color, bool? hidden, int? extraMisses, int? missLimit, int? labsDone, int? labsTotal}) => SubjectCard(
        short: short ?? this.short,
        color: color ?? this.color,
        hidden: hidden ?? this.hidden,
        extraMisses: (extraMisses ?? this.extraMisses).clamp(0, 999),
        missLimit: (missLimit ?? this.missLimit).clamp(0, 999),
        labsDone: (labsDone ?? this.labsDone).clamp(0, (labsTotal ?? this.labsTotal).clamp(0, 99)),
        labsTotal: (labsTotal ?? this.labsTotal).clamp(0, 99),
      );

  factory SubjectCard.fromJson(Map<String, dynamic> j) {
    int number(String key) => (j[key] as num?)?.toInt() ?? 0;
    return SubjectCard(
      short: j['short'] as String? ?? '',
      color: number('color'),
      hidden: j['hidden'] as bool? ?? false,
      extraMisses: number('extraMisses'),
      missLimit: number('missLimit'),
      labsDone: number('labsDone'),
      labsTotal: number('labsTotal'),
    );
  }

  Map<String, dynamic> toJson() => {
        if (short.isNotEmpty) 'short': short,
        if (color != 0) 'color': color,
        if (hidden) 'hidden': true,
        if (extraMisses != 0) 'extraMisses': extraMisses,
        if (missLimit != 0) 'missLimit': missLimit,
        if (labsDone != 0) 'labsDone': labsDone,
        if (labsTotal != 0) 'labsTotal': labsTotal,
      };

  @override
  bool operator ==(Object other) =>
      other is SubjectCard &&
      other.short == short &&
      other.color == color &&
      other.hidden == hidden &&
      other.extraMisses == extraMisses &&
      other.missLimit == missLimit &&
      other.labsDone == labsDone &&
      other.labsTotal == labsTotal;

  @override
  int get hashCode => Object.hash(short, color, hidden, extraMisses, missLimit, labsDone, labsTotal);
}

typedef SubjectCards = Map<String, SubjectCard>;

SubjectCard cardOf(SubjectCards cards, String subject) => cards[subject] ?? SubjectCard.empty;

String shownSubject(SubjectCards cards, String subject) {
  final short = cardOf(cards, subject).short;
  return short.isEmpty ? subject : short;
}

Set<String> hiddenSubjects(SubjectCards cards) => {for (final e in cards.entries) if (e.value.hidden) e.key};

const defaultKit = ['Зачётная книжка', 'Ручка', 'Конспект'];

const kitLimit = 12;

class ExamKit {
  const ExamKit({this.items = defaultKit, this.done = const [], this.day = ''});
  final List<String> items;
  final List<String> done;
  final String day;

  Set<String> takenOn(String date) => day == date ? done.toSet() : const {};

  ExamKit toggled(String item, String date) {
    final taken = takenOn(date);
    return ExamKit(items: items, day: date, done: taken.contains(item) ? [for (final t in taken) if (t != item) t] : [...taken, item]);
  }

  ExamKit withItem(String text) {
    final item = text.trim();
    return item.isEmpty || items.contains(item) || items.length >= kitLimit ? this : ExamKit(items: [...items, item], done: done, day: day);
  }

  ExamKit without(String item) => ExamKit(items: [for (final i in items) if (i != item) i], done: [for (final i in done) if (i != item) i], day: day);

  factory ExamKit.fromJson(Map<String, dynamic> j) => ExamKit(
        items: [for (final i in (j['items'] as List? ?? defaultKit)) i as String],
        done: [for (final i in (j['done'] as List? ?? const [])) i as String],
        day: j['day'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {'items': items, 'done': done, 'day': day};
}

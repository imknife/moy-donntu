enum SavedKind { group, teacher, room }

class SavedRef {
  const SavedRef(this.kind, this.name);
  final SavedKind kind;
  final String name;

  String get id => '${kind.name}:$name';

  @override
  bool operator ==(Object other) => other is SavedRef && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

List<SavedRef> orderedSaved({required List<String> groups, required List<String> teachers, required List<String> rooms, required List<String> order}) {
  final all = [
    for (final g in groups) SavedRef(SavedKind.group, g),
    for (final t in teachers) SavedRef(SavedKind.teacher, t),
    for (final r in rooms) SavedRef(SavedKind.room, r),
  ];
  final place = {for (final (i, id) in order.indexed) id: i};
  final indexed = [for (final (i, ref) in all.indexed) (place[ref.id] ?? order.length + i, ref)]..sort((a, b) => a.$1 - b.$1);
  return [for (final e in indexed) e.$2];
}

List<T> moved<T>(List<T> list, int from, int to) {
  final out = [...list];
  final item = out.removeAt(from);
  out.insert(to, item);
  return out;
}

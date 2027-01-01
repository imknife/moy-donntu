class Book {
  const Book({required this.title, required this.url, this.detail = '', this.authors = '', this.year = '', this.publisher = ''});
  final String title;
  final String url;
  final String detail;
  final String authors;
  final String year;
  final String publisher;

  bool get own => Uri.tryParse(url)?.host.endsWith('donntu.ru') ?? false;

  String get source => own ? 'ДонНТУ' : (url.contains('iprbookshop') ? 'IPRbooks' : Uri.tryParse(url)?.host ?? '');

  factory Book.fromJson(Map<String, dynamic> j) => Book(
        title: j['title'] as String,
        url: j['url'] as String,
        detail: j['detail'] as String? ?? '',
        authors: j['authors'] as String? ?? '',
        year: j['year'] as String? ?? '',
        publisher: j['publisher'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {'title': title, 'url': url, 'detail': detail, 'authors': authors, 'year': year, 'publisher': publisher};
}

String _clean(Object? v) => '${v ?? ''}'.replaceAll(RegExp(r'\s*\[Эле[кт]{1,2}ронный ресурс\]\s*'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

List<Book> parseBooks(Object? items) {
  final out = <String, Book>{};
  for (final x in items is List ? items : const []) {
    if (x is! Map || x['deleted'] == true) continue;
    final title = _clean(x['litName']);
    final url = '${x['adress'] ?? ''}'.trim().replaceFirst('://ed.donntu.org', '://ed.donntu.ru');
    if (title.isEmpty || !(Uri.tryParse(url)?.hasAuthority ?? false)) continue;
    out.putIfAbsent(url, () => Book(title: title, url: url, detail: _clean(x['nameProlong']), authors: _clean(x['authors']), year: _clean(x['imprintDate']), publisher: _clean(x['publishing'])));
  }
  final all = out.values.toList();
  int year(Book b) => int.tryParse(RegExp(r'\d{4}').firstMatch(b.year)?[0] ?? '') ?? 0;
  final order = {for (final (i, b) in all.indexed) b: i};
  return all..sort((a, b) => a.own != b.own ? (a.own ? -1 : 1) : (year(a) != year(b) && a.own ? year(b) - year(a) : order[a]! - order[b]!));
}

List<String> bookQueries(String subject) {
  final name = subject.replaceAll(RegExp(r'\([^)]*\)|п/г\s*\d+|^\s*К[ПР]\s+|["«»]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  final words = name.split(' ');
  return {name, if (words.length > 2) words.take(2).join(' ')}.where((q) => q.length > 2).toList();
}

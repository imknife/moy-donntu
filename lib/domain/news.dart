enum NewsFeed {
  all('https://donntu.ru/rss.xml'),
  contests('https://donntu.ru/taxonomy/term/2/feed');

  const NewsFeed(this.url);
  final String url;
}

class NewsItem {
  const NewsItem({required this.id, required this.title, required this.url, required this.time, this.image = '', this.text = const [], this.links = const []});
  final String id;
  final String title;
  final String url;
  final int time;
  final String image;
  final List<String> text;
  final List<(String, String)> links;

  DateTime get day {
    final t = DateTime.fromMillisecondsSinceEpoch(time, isUtc: true).add(const Duration(hours: 3));
    return DateTime.utc(t.year, t.month, t.day);
  }

  factory NewsItem.fromJson(Map<String, dynamic> j) => NewsItem(
        id: j['id'] as String,
        title: j['title'] as String,
        url: j['url'] as String,
        time: (j['time'] as num).toInt(),
        image: j['image'] as String? ?? '',
        text: [for (final t in (j['text'] as List? ?? const [])) t as String],
        links: [for (final l in (j['links'] as List? ?? const [])) ((l as List)[0] as String, l[1] as String)],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'url': url,
        'time': time,
        if (image.isNotEmpty) 'image': image,
        if (text.isNotEmpty) 'text': text,
        if (links.isNotEmpty) 'links': [for (final (title, url) in links) [title, url]],
      };
}

const _names = {'amp': '&', 'lt': '<', 'gt': '>', 'quot': '"', 'apos': "'", 'nbsp': ' ', 'laquo': '«', 'raquo': '»', 'ndash': '–', 'mdash': '—', 'hellip': '…', 'ldquo': '“', 'rdquo': '”', 'bdquo': '„', 'minus': '−', 'deg': '°', 'times': '×', 'shy': ''};

String unescapeHtml(String text) => text.replaceAllMapped(RegExp(r'&(#x[0-9a-fA-F]+|#\d+|[a-zA-Z]+);'), (m) {
      final code = m[1]!;
      if (!code.startsWith('#')) return _names[code] ?? m[0]!;
      final value = code.startsWith('#x') ? int.tryParse(code.substring(2), radix: 16) : int.tryParse(code.substring(1));
      return value == null || value <= 0 || value > 0x10FFFF ? '' : String.fromCharCode(value);
    });

String _plain(String html) => unescapeHtml(html.replaceAll(RegExp(r'<[^>]*>'), '')).replaceAll(RegExp(r'[\s\u00a0]+'), ' ').trim();

final _months = {for (final (i, m) in const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'].indexed) m: i + 1};

int? feedTime(String text) {
  final m = RegExp(r'(\d{1,2}) ([A-Z][a-z]{2}) (\d{4}) (\d{2}):(\d{2}):(\d{2}) ([+-])(\d{2})(\d{2})').firstMatch(text);
  final month = _months[m?[2]];
  if (m == null || month == null) return null;
  int n(int i) => int.parse(m[i]!);
  final shift = (n(8) * 60 + n(9)) * (m[7] == '-' ? -1 : 1);
  return DateTime.utc(n(3), month, n(1), n(4), n(5), n(6)).subtract(Duration(minutes: shift)).millisecondsSinceEpoch;
}

const _vague = {'тут', 'здесь', 'ссылка', 'ссылке', 'подробнее'};

String _absolute(String url) => url.startsWith('/') ? 'https://donntu.ru$url' : url;

List<NewsItem> parseNews(String xml) {
  final out = <String, NewsItem>{};
  for (final m in RegExp(r'<item>(.*?)</item>', dotAll: true).allMatches(xml)) {
    String field(String name) => (RegExp('<$name[^>]*>(.*?)</$name>', dotAll: true).firstMatch(m[1]!)?[1] ?? '').trim();
    final title = _plain(unescapeHtml(field('title')));
    final url = unescapeHtml(field('link'));
    final time = feedTime(field('pubDate'));
    if (title.isEmpty || time == null || !url.startsWith('https://donntu.ru/') || url.contains('/gallery/')) continue;
    final html = unescapeHtml(field('description')).replaceAll(RegExp(r'<(script|style)\b.*?</\1>', dotAll: true), '');
    final picture = RegExp(r'field--name-field-image.*?<img[^>]*?src="([^"]+)"', dotAll: true).firstMatch(html)?[1] ?? '';
    final image = _absolute(unescapeHtml(picture));
    final start = html.indexOf('field--name-body');
    final from = start < 0 ? -1 : html.indexOf('>', start);
    final end = from < 0 ? -1 : html.indexOf('<div class="field field--name', from);
    final body = from < 0 ? '' : html.substring(from + 1, end < 0 ? html.length : end);
    final text = [
      for (final part in body.replaceAll(RegExp(r'<li[^>]*>'), '\u0001• ').split(RegExp(r'\u0001|</p>|</li>|</tr>|</h\d>|<br\s*/?>')))
        if (_plain(part) case final line when line.isNotEmpty && line != '•') line,
    ];
    final links = <String, String>{};
    for (final a in RegExp(r'<a\b[^>]*?href="([^"]+)"[^>]*>(.*?)</a>', dotAll: true).allMatches(body)) {
      final to = _absolute(unescapeHtml(a[1]!.trim()));
      if (!to.startsWith('http://') && !to.startsWith('https://')) continue;
      final label = _plain(a[2]!);
      if ((links[to] ?? '').length < label.length || !links.containsKey(to)) links[to] = label;
    }
    final id = Uri.parse(url).path;
    out.putIfAbsent(
      id,
      () => NewsItem(
        id: id,
        title: title,
        url: url,
        time: time,
        image: image.startsWith('https://') ? image : '',
        text: text,
        links: [for (final e in links.entries) (e.value.length < 3 || _vague.contains(e.value.toLowerCase()) || e.value.startsWith('http') ? Uri.parse(e.key).host : e.value, e.key)],
      ),
    );
  }
  return out.values.toList()..sort((a, b) => b.time - a.time);
}

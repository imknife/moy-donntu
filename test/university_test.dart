import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_lab/app.dart';
import 'package:flutter_lab/data/ace_client.dart';
import 'package:flutter_lab/data/app_controller.dart';
import 'package:flutter_lab/data/news.dart';
import 'package:flutter_lab/data/records.dart';
import 'package:flutter_lab/data/secret_store.dart';
import 'package:flutter_lab/domain/admission.dart';
import 'package:flutter_lab/domain/aid.dart';
import 'package:flutter_lab/domain/books.dart';
import 'package:flutter_lab/domain/help_desk.dart';
import 'package:flutter_lab/domain/news.dart';
import 'package:flutter_lab/domain/study_tools.dart';
import 'package:flutter_lab/domain/time_utils.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

final screen = GlobalKey();

String escaped(String text) => text.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');

String entry(String id, String title, String date, {String body = '<p>Текст</p>', String section = 'news'}) => '<item> <title>$title </title> <link>https://donntu.ru/$section/$id</link> '
    '<description>${escaped('<script>var p = "<p>мусор</p>";</script><style>.a{}</style><div class="field field--name-field-image"><a href="x"><img typeof="foaf:Image" src="https://donntu.ru/$id.jpg?itok=1&amp;v=2"></a></div><div class="field field--name-body field--type-text"><div class="field__items">$body</div></div><div class="field field--name-field-tags">Метки</div>')}</description> '
    '<pubDate>$date</pubDate> <guid isPermaLink="false">1</guid> </item>';

String feed(List<String> items) => '<?xml version="1.0"?><rss><channel><title>ДонНТУ</title>${items.join()}</channel></rss>';

class _Server {
  _Server(this.server);
  final HttpServer server;
  String body = '';
  int status = 200;
  int hits = 0;

  static Future<_Server> start() async {
    final s = _Server(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));
    s.server.listen((r) async {
      s.hits++;
      r.response.statusCode = s.status;
      r.response.headers.contentType = ContentType('application', 'rss+xml', charset: 'utf-8');
      r.response.write(s.body);
      await r.response.close();
    });
    return s;
  }

  HttpClient client() => _Redirect(HttpClient(), server.port);
}

class _Redirect implements HttpClient {
  _Redirect(this._inner, this._port);
  final HttpClient _inner;
  final int _port;

  @override
  Future<HttpClientRequest> getUrl(Uri url) => _inner.getUrl(Uri(scheme: 'http', host: '127.0.0.1', port: _port, path: url.path));

  @override
  void close({bool force = false}) => _inner.close(force: force);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> open(WidgetTester tester, String page) async {
  tester.state<NavigatorState>(find.byType(Navigator).first).pushNamed(page);
  await settle(tester);
}

void main() {
  setUpAll(loadFonts);

  final sample = feed([
    entry('id1', 'Каток &amp;quot;Арена&amp;quot;', 'Thu, 31 Dec 2026 22:30:00 +0000', body: '<p>Сбор в&nbsp;<strong>10:00</strong></p><ul><li>коньки</li><li>чай</li></ul><p><a href="/docs/a.pdf">Положение</a> <a href="https://t.me/x">тут</a></p>'),
    entry('id2', 'Конкурс', 'Fri, 01 Jan 2027 09:00:00 +0300'),
    entry('id3', 'Альбом', 'Fri, 01 Jan 2027 10:00:00 +0300', section: 'gallery'),
    '<item><title>Без даты</title><link>https://donntu.ru/news/id4</link></item>',
    entry('id5', 'Чужая', 'Fri, 01 Jan 2027 10:00:00 +0300').replaceAll('https://donntu.ru/news', 'https://evil.example/news'),
  ]);

  test('лента сайта разбирается', () {
    final items = parseNews(sample);
    expect([for (final i in items) i.title], ['Конкурс', 'Каток "Арена"']);
    final first = items.last;
    expect(first.day, DateTime.utc(2027, 1, 1));
    expect(first.text, ['Сбор в 10:00', '• коньки', '• чай', 'Положение тут']);
    expect(first.image, 'https://donntu.ru/id1.jpg?itok=1&v=2');
    expect(first.links, [('Положение', 'https://donntu.ru/docs/a.pdf'), ('t.me', 'https://t.me/x')]);
    final back = NewsItem.fromJson(jsonDecode(jsonEncode(first.toJson())) as Map<String, dynamic>);
    expect(jsonEncode(back.toJson()), jsonEncode(first.toJson()));
    expect(parseNews('<html>ошибка</html>'), isEmpty);
  });

  test('новости хранятся, не запрашиваются часто и переживают сбой сайта', () async {
    HttpOverrides.global = null;
    final site = await _Server.start();
    addTearDown(() => site.server.close(force: true));
    var now = 1800000000000;
    final records = MemoryRecords();
    NewsService service() => NewsService(records, factory: site.client, clock: () => now);
    site.body = sample;
    final one = service();
    await Future.wait([one.refresh(NewsFeed.all), one.refresh(NewsFeed.all)]);
    expect((site.hits, one.feeds[NewsFeed.all]!.value.data!.length), (1, 2));
    final two = service();
    await two.refresh(NewsFeed.all);
    expect((site.hits, two.find('/news/id2')?.title), (1, 'Конкурс'));
    now += NewsService.pause;
    site.body = feed([entry('id9', 'Свежая', 'Sat, 02 Jan 2027 09:00:00 +0300')]);
    await two.refresh(NewsFeed.all);
    expect([for (final i in two.feeds[NewsFeed.all]!.value.data!) i.title], ['Свежая', 'Конкурс', 'Каток "Арена"']);
    site.status = 503;
    await two.refresh(NewsFeed.all, force: true);
    final state = two.feeds[NewsFeed.all]!.value;
    expect((state.offline, state.loading, state.data!.length), (true, false, 3));
    await two.refresh(NewsFeed.contests);
    expect(two.feeds[NewsFeed.contests]!.value.error, isA<NewsError>());
  });

  test('периоды и суммы матподдержки', () {
    expect(aidGrounds.length, 20);
    expect({for (final g in aidGrounds) g.id}, {for (var i = 1; i <= 20; i++) i});
    expect((aidGround(1)!.limit, aidGround(12)!.limit, aidGround(15)!.limit), (57039, 28519, 19013));
    String window(int y, int m, int d) => switch (aidWindow(DateTime.utc(y, m, d))) { final w => '${ymd(w.from)} ${ymd(w.to)}' };
    expect(window(2027, 1, 2), '2027-03-01 2027-03-15');
    expect(window(2027, 3, 15), '2027-03-01 2027-03-15');
    expect(window(2027, 3, 16), '2027-06-01 2027-06-15');
    expect(window(2026, 12, 11), '2027-03-01 2027-03-15');
    expect(spanLabel(DateTime.utc(2027, 11, 20), DateTime.utc(2027, 12, 10)), '20 ноября – 10 декабря');
  });

  test('часы библиотеки учитывают выходные, праздники и санитарный день', () {
    expect(cleaningDay(2027, 1, DateTime.tuesday), DateTime.utc(2027, 1, 26));
    String hours(int m, int d, int h, [Set<String> off = const {}]) => libraryHours(DateTime.utc(2027, m, d), h * 60, holidays: off);
    expect(hours(1, 14, 7), 'Откроется в 8:00');
    expect(hours(1, 14, 16), 'Открыта до 17:00');
    expect(hours(1, 15, 16), 'Закрыта, откроется 18 января в 8:00');
    expect(hours(1, 26, 10), 'Закрыта, откроется 27 января в 8:00');
    expect(hours(1, 7, 10, {'2027-01-07', '2027-01-08'}), 'Закрыта, откроется 11 января в 8:00');
    for (final d in desks) {
      expect(d.phones.isNotEmpty || d.mail.isNotEmpty, isTrue, reason: d.title);
    }
  });

  test('книги: методички вуза первыми, старый адрес исправлен', () {
    Map<String, dynamic> row(String name, String url, String year) => {'litName': name, 'adress': url, 'imprintDate': year, 'authors': 'Автор', 'nameProlong': null};
    final books = parseBooks([row('Учебник', 'https://www.iprbookshop.ru/1.html', '2025'), row('Методичка [Электронный ресурс]', 'http://ed.donntu.org/books/1.pdf', '2019'), row('Новая', 'http://ed.donntu.ru/books/2.pdf', '2024'), row('Без ссылки', '', '2020'), row('Повтор', 'http://ed.donntu.ru/books/2.pdf', '2024')]);
    expect([for (final b in books) (b.title, b.source)], [('Новая', 'ДонНТУ'), ('Методичка', 'ДонНТУ'), ('Учебник', 'IPRbooks')]);
    expect(books[1].url, 'http://ed.donntu.ru/books/1.pdf');
    expect(parseBooks('сбой'), isEmpty);
    expect(bookQueries('КП "Базы данных"'), ['Базы данных']);
    expect(bookQueries('Теория автоматов и формальных языков (п/г 1)'), ['Теория автоматов и формальных языков', 'Теория автоматов']);
  });

  Future<AppController> start(WidgetTester tester, {String group = 'ПИ-25а', MemoryRecords? records, MemorySecretStore? secrets, AceClient? ace, Map<String, Object> prefs = const {}, Size size = const Size(420, 900), DateTime? now}) async {
    final c = await makeController(group: group, now: now ?? DateTime.utc(2027, 1, 14, 9), records: records, secrets: secrets, ace: ace, stored: {'preferences': jsonEncode({'onboarded': true, ...prefs})});
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(RepaintBoundary(key: screen, child: App(controller: c)));
    await settle(tester);
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    return c;
  }

  MemoryRecords savedNews(List<NewsItem> items) => MemoryRecords()..data['news:all'] = jsonEncode({'at': DateTime.utc(2027, 1, 14, 8).millisecondsSinceEpoch, 'items': [for (final i in items) i.toJson()]});

  testWidgets('новости открываются без сети', (tester) async {
    await start(tester, records: savedNews(parseNews(sample)));
    await open(tester, '/news');
    expect(find.text('Каток "Арена"'), findsOneWidget);
    await tester.tap(find.text('Каток "Арена"'));
    await settle(tester);
    expect(find.text('• коньки'), findsOneWidget);
    expect(find.text('Положение'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('матподдержка: документы отмечаются, срок попадает в дедлайны', (tester) async {
    final c = await start(tester);
    await open(tester, '/aid');
    await tester.tap(find.text('Добавить в дедлайны'));
    await settle(tester);
    expect((c.store.deadlines.value.single.id, c.store.deadlines.value.single.due), ('aid-2027-03-01', '2027-03-01'));
    expect(find.text('В дедлайнах'), findsOneWidget);
    await tester.tap(find.text('Брак'));
    await settle(tester);
    expect(find.textContaining('38'), findsWidgets);
    await tester.tap(find.text('Копия свидетельства о браке'));
    await settle(tester);
    expect(find.text('1 из 2'), findsOneWidget);
    expect(Applicant.fromJson(c.store.applicant.value.toJson()).done, contains('a-5-0'));
  });

  testWidgets('срок повышенной стипендии считается от конца сессии', (tester) async {
    await start(tester);
    await open(tester, '/stipend');
    await tester.tap(find.text('Документы в деканат до 7 февраля'));
    await settle(tester);
    expect(find.text('Документы в деканат до 7 февраля, в дедлайнах'), findsOneWidget);
  });

  testWidgets('служба открывается с телефоном и картой', (tester) async {
    await start(tester);
    await open(tester, '/help');
    await tester.tap(find.text('Учебный отдел').first);
    await settle(tester);
    expect(find.text('+7 (856) 301-07-75'), findsOneWidget);
    await tester.tap(find.text('Аудитория 2.243'));
    await settle(tester);
    expect(find.textContaining('2.243'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('четвёртый курс получает график из кабинета', (tester) async {
    final c = await start(tester, group: 'ПИ-23а', size: const Size(420, 2400));
    final calendar = c.model.value!.pkg.calendar!;
    expect(periodName[currentPeriod(calendar, DateTime.utc(2027, 5, 1))!.kind], 'Практика');
    expect(periodName[currentPeriod(calendar, DateTime.utc(2027, 6, 1))!.kind], 'Дипломная работа');
    for (var i = 1; i < calendar.periods.length; i++) {
      expect(addDays(parseYmd(calendar.periods[i - 1].to)!, 1), parseYmd(calendar.periods[i].from), reason: calendar.periods[i].from);
    }
    await open(tester, '/academic');
    await pumpUntilFound(tester, find.text('Дипломная работа'));
    expect(find.text('Дипломная работа'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('книги без входа предлагают войти', (tester) async {
    await start(tester);
    await open(tester, '/books?subject=${Uri.encodeQueryComponent('Базы данных')}');
    expect(find.text('Войти'), findsOneWidget);
  });

  testWidgets('книги приходят из кабинета, видны без сети и стираются при выходе', (tester) async {
    HttpOverrides.global = null;
    final server = (await tester.runAsync(() => HttpServer.bind(InternetAddress.loopbackIPv4, 0)))!;
    addTearDown(() => server.close(force: true));
    final asked = <String>[];
    var down = false;
    server.listen((r) async {
      if (down) r.response.statusCode = 503;
      final query = r.uri.queryParameters['search'];
      if (query != null) asked.add(query);
      final data = switch (r.uri.path) {
        '/api/tokenauth' => {'user': {'studentID': 5, 'userID': -5}},
        '/api/UniversityLibrary/RpLit' => {
            'total': 1,
            'items': query == 'Теория автоматов' ? [{'litName': 'Автоматы [Электронный ресурс]', 'adress': 'http://ed.donntu.org/books/7.pdf', 'imprintDate': '2022', 'authors': 'Автор А.А.'}] : <Object>[],
          },
        _ => null,
      };
      r.response.headers.contentType = ContentType.json;
      r.response.write(jsonEncode({'state': data == null ? 0 : 1, 'msg': '', 'data': data}));
      await r.response.close();
    });
    final secrets = MemorySecretStore();
    final records = MemoryRecords();
    await secrets.write('ds:ace:token', 'tok');
    await secrets.write('donntu-server-session', 'local:abc');
    final c = await start(tester, secrets: secrets, records: records, ace: AceClient(baseUrl: 'http://127.0.0.1:${server.port}', secrets: secrets, records: records));
    await c.auth.restore();
    const subject = 'Теория автоматов и формальных языков';
    await open(tester, '/books?subject=${Uri.encodeQueryComponent(subject)}');
    await pumpUntilFound(tester, find.text('Автоматы'));
    expect(asked, [subject, 'Теория автоматов']);
    expect(find.text('Автор А.А. · 2022'), findsOneWidget);
    down = true;
    final again = c.auth.books(subject);
    unawaited(again.refresh());
    for (var i = 0; i < 40 && (again.value.loading || !again.value.hasData); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect((again.value.offline, again.value.data!.single.url), (true, 'http://ed.donntu.ru/books/7.pdf'));
    await c.auth.logout();
    expect(records.data.keys.where((k) => k.contains('books')), isEmpty);
    await settle(tester);
  });

  final dir = Platform.environment['SHOT_DIR'];
  final rss = Platform.environment['RSS_DIR'];
  if (dir == null || rss == null) return;
  final real = parseNews(File('$rss/all.xml').readAsStringSync());

  test('настоящая лента', () {
    for (final name in ['all', 'konk']) {
      final items = parseNews(File('$rss/$name.xml').readAsStringSync());
      for (final i in items) {
        stdout.writeln('$name ${ymd(i.day)} ${i.title} | ${i.text.length} | ${i.image.isNotEmpty} | ${i.links.length} | ${i.text.take(2).join(' / ')}');
      }
    }
  });

  for (final theme in ['light', 'dark']) {
    for (final (name, size) in [('', const Size(400, 1500)), if (theme == 'light') ('-320', const Size(320, 1500))]) {
      testWidgets('снимки $theme$name', (tester) async {
        await start(tester, records: savedNews(real), prefs: {'theme': theme, if (name.isNotEmpty) 'largeText': true}, size: size);
        for (final page in ['news', 'news-item?id=${real.first.id}', 'aid', 'aid-ground?id=16', 'help', 'library', 'books', 'stipend', 'parents', 'services']) {
          page == 'services' ? await tester.tap(find.text('Сервисы')) : await open(tester, '/$page');
          await settle(tester);
          final boundary = screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final image = await boundary.toImage();
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            File('$dir/uni-${page.split('?').first}-$theme$name.png').writeAsBytesSync(data!.buffer.asUint8List());
          });
          if (page != 'services') {
            tester.state<NavigatorState>(find.byType(Navigator).first).pop();
            await settle(tester);
          }
        }
        await open(tester, '/help');
        await tester.tap(find.text('Карьера'));
        await settle(tester);
        final boundary = screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final data = await (await boundary.toImage()).toByteData(format: ui.ImageByteFormat.png);
          File('$dir/uni-desk-$theme$name.png').writeAsBytesSync(data!.buffer.asUint8List());
        });
      });
    }
  }
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter_lab/data/feed.dart';
import 'package:flutter_lab/data/loader.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

Map<String, List<int>> _publish(SeedBytes bytes, {required int version, String? brokenSha, Map<String, Object> groups = const {}}) {
  final parts = {'seed': bytes.seed, 'teachers': bytes.teachers, 'session': bytes.session!};
  final files = <String, Map<String, String>>{};
  final out = <String, List<int>>{};
  for (final e in parts.entries) {
    final sha = digestOf(e.value);
    final path = '${e.key}-${sha.substring(0, 8)}.json';
    files[e.key] = {'path': path, 'sha256': brokenSha ?? sha};
    out['/$path'] = e.value;
  }
  out['/index.json'] = utf8.encode(jsonEncode({'schema': 1, 'version': version, 'files': files, 'groups': groups}));
  return out;
}

Future<(HttpServer, List<String>)> _serve(Map<String, List<int>> Function() files) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final asked = <String>[];
  server.listen((request) {
    asked.add(request.uri.path);
    final body = files()[request.uri.path];
    if (body == null) {
      request.response.statusCode = 404;
    } else {
      request.response.add(body);
    }
    request.response.close();
  });
  addTearDown(() => server.close(force: true));
  return (server, asked);
}

SeedBytes _changedSession(SeedBytes base) {
  final json = jsonDecode(utf8.decode(base.session!)) as Map<String, dynamic>;
  final rows = (json['groups'] as Map<String, dynamic>)['ПИ-25а'] as List;
  (rows.firstWhere((r) => (r as Map)['kind'] == 'exam') as Map)['rooms'] = ['4.999'];
  return SeedBytes(base.seed, base.teachers, session: utf8.encode(jsonEncode(json)));
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('feed'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('описание данных: чужие пути, схема и хеши отклоняются', () {
    final good = utf8.decode(_publish(readSeed(), version: 5)['/index.json']!);
    expect(FeedIndex.tryParse(good)!.version, 5);
    expect(FeedIndex.tryParse(good.replaceAll('seed-', '../seed-')), isNull);
    expect(FeedIndex.tryParse(good.replaceAll('"schema":1', '"schema":2')), isNull);
    expect(FeedIndex.tryParse('[]'), isNull);
  });

  test('скачивается только изменённый файл, данные переживают перезапуск', () async {
    final base = readSeed();
    final next = _changedSession(base);
    final (server, asked) = await _serve(() => _publish(next, version: 7, groups: {'ПИ-25а': {'version': 7, 'note': 'Экзамен: аудитория 4.999'}}));
    final feed = DataFeed(dir, base: 'http://127.0.0.1:${server.port}/');
    final result = await feed.update(base);
    expect(result.outcome, FeedOutcome.updated);
    expect(asked, hasLength(2));
    expect(result.bytes!.notes['ПИ-25а']!.note, contains('4.999'));
    final restored = await feed.read(base);
    expect(restored.version, 7);
    expect(restored.sessionBook.forGroup('ПИ-25а').any((e) => e.rooms.contains('4.999')), isTrue);
    expect((await feed.update(restored)).outcome, FeedOutcome.current);
  });

  test('битый файл и пропавшая сеть не портят расписание', () async {
    final base = readSeed();
    final (server, _) = await _serve(() => _publish(_changedSession(base), version: 7, brokenSha: 'a' * 64));
    final feed = DataFeed(dir, base: 'http://127.0.0.1:${server.port}/');
    expect((await feed.update(base)).outcome, FeedOutcome.unreachable);
    expect((await DataFeed(dir, base: 'http://127.0.0.1:1/').update(base)).outcome, FeedOutcome.unreachable);
    expect(identical(await feed.read(base), base), isTrue);
  });

  test('повреждённая копия на телефоне заменяется встроенной', () async {
    final base = readSeed();
    File('${dir.path}/index.json').writeAsStringSync('{');
    expect(identical(await DataFeed(dir).read(base), base), isTrue);
  });

  test('новые данные сразу попадают в открытое расписание и уведомления', () async {
    final app = await makeController(group: 'ПИ-25а');
    final before = app.model.value;
    final next = _changedSession(app.bytes);
    await app.applyData(SeedBytes(next.seed, next.teachers, session: next.session, version: 9, notes: const {'ПИ-25а': (version: 9, note: 'Экзамен: аудитория 4.999')}));
    expect(identical(app.model.value, before), isFalse);
    expect(app.model.value!.pkg.planned.any((e) => e.rooms.contains('4.999')), isTrue);
    expect(app.dataVersion.value, 9);
    expect(app.dataNote!.version, 9);
  });
}

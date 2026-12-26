import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_lab/data/native_bridge.dart';
import 'package:flutter_lab/data/store.dart';
import 'package:flutter_lab/data/updater.dart';
import 'package:flutter_test/flutter_test.dart';

final _hash = 'a' * 64;

String _feed({int build = 7, String url = 'https://example.org/app.apk', String? sha}) =>
    jsonEncode({'build': build, 'version': '1.0.0', 'url': url, 'sha256': sha ?? _hash, 'notes': 'Что нового'});

class _Bridge extends NoNativeBridge {
  _Bridge(this.build);
  final int build;

  @override
  bool get available => true;

  @override
  Future<int> buildNumber() async => build;
}

class _Checker extends UpdateChecker {
  _Checker(this.result);
  final UpdateLookup result;
  List<String> asked = const [];

  @override
  Future<UpdateLookup> latest(List<String> feeds, {required int current}) async {
    asked = feeds;
    return result;
  }
}

Future<HttpServer> _serve(Map<String, String> files) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) {
    final body = files[request.uri.path];
    if (body == null) {
      request.response.statusCode = 404;
    } else {
      request.response.write(body);
    }
    request.response.close();
  });
  return server;
}

void main() {
  test('описание обновления: берётся только https и корректный хеш', () {
    expect(UpdateInfo.tryParse(_feed())!.build, 7);
    expect(UpdateInfo.tryParse(_feed(url: 'http://example.org/app.apk')), isNull);
    expect(UpdateInfo.tryParse(_feed(sha: 'abc')), isNull);
    expect(UpdateInfo.tryParse(_feed(sha: 'A' * 64))!.sha256, _hash);
    expect(UpdateInfo.tryParse('не json'), isNull);
    expect(UpdateInfo.tryParse('{"build": 3}'), isNull);
  });

  test('адреса проверки: GitHub, зеркало на сервере и тестовый канал только по коду', () {
    final origin = serverOrigin('https://api.mydonntu.ru:8443/api');
    expect(origin, 'https://api.mydonntu.ru:8443');
    expect(updateFeeds(origin: origin, betaCode: '', beta: false), [githubUpdateFeed, 'https://api.mydonntu.ru:8443/app/latest.json']);
    expect(updateFeeds(origin: origin, betaCode: 'k7x2qd', beta: false).length, 2);
    expect(updateFeeds(origin: origin, betaCode: 'k7x2qd', beta: true).last, 'https://api.mydonntu.ru:8443/app/beta-k7x2qd/latest.json');
    expect(updateFeeds(origin: origin, betaCode: '../x', beta: true).length, 2);
    expect(updateFeeds(origin: null, betaCode: 'k7x2qd', beta: true), [githubUpdateFeed]);
    expect(serverOrigin(null), isNull);
    expect(validBetaCode('k7x2qd'), isTrue);
    expect(validBetaCode('a/b'), isFalse);
  });

  test('проверка берёт самую новую сборку из ответивших и ничего не предлагает за равной', () async {
    final server = await _serve({'/a.json': _feed(build: 8), '/b.json': _feed(build: 9), '/c.json': 'мусор'});
    addTearDown(() => server.close(force: true));
    final base = 'http://127.0.0.1:${server.port}';
    final checker = UpdateChecker();
    final best = await checker.latest(['$base/a.json', '$base/b.json', '$base/c.json', '$base/none.json'], current: 6);
    expect(best.reached, isTrue);
    expect(best.info!.build, 9);
    final same = await checker.latest(['$base/a.json'], current: 8);
    expect(same.reached, isTrue);
    expect(same.info, isNull);
    final dead = await checker.latest(['http://127.0.0.1:1/x.json'], current: 1);
    expect(dead.reached, isFalse);
    expect(dead.info, isNull);
  });

  test('сервис: нет связи, последняя версия, доступно обновление', () async {
    final prefs = ValueNotifier(const Prefs().copyWith(betaCode: 'k7x2qd', betaOn: true));
    final offline = _Checker((info: null, reached: false));
    final service = UpdateService(native: _Bridge(6), prefs: prefs, apiUrl: 'https://api.mydonntu.ru:8443/api', checker: offline);
    addTearDown(service.dispose);
    await service.check();
    expect(service.value.stage, UpdateStage.idle);
    await service.check(manual: true);
    expect(service.value.stage, UpdateStage.failed);
    expect(offline.asked.length, 3);
    expect(service.current, 6);

    final latest = UpdateService(native: _Bridge(6), prefs: prefs, apiUrl: null, checker: _Checker((info: null, reached: true)));
    addTearDown(latest.dispose);
    await latest.check(manual: true);
    expect(latest.value.stage, UpdateStage.upToDate);
    await latest.check();
    expect(latest.value.stage, UpdateStage.idle);

    final info = UpdateInfo.tryParse(_feed())!;
    final fresh = UpdateService(native: _Bridge(6), prefs: prefs, apiUrl: null, checker: _Checker((info: info, reached: true)));
    addTearDown(fresh.dispose);
    await fresh.check();
    expect(fresh.value.stage, UpdateStage.available);
    expect(fresh.value.pending, isTrue);
    expect(fresh.value.info!.build, 7);
  });

  test('сервис без Android не ходит в сеть', () async {
    final checker = _Checker((info: UpdateInfo.tryParse(_feed()), reached: true));
    final service = UpdateService(native: const NoNativeBridge(), prefs: ValueNotifier(const Prefs()), apiUrl: null, checker: checker);
    addTearDown(service.dispose);
    await service.check();
    expect(checker.asked, isEmpty);
    expect(service.value.stage, UpdateStage.idle);
  });
}

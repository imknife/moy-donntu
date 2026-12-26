import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'native_bridge.dart';
import 'store.dart';

const githubUpdateFeed = 'https://github.com/imknife/moy-donntu/releases/latest/download/latest.json';

final _betaCodePattern = RegExp(r'^[A-Za-z0-9_-]{4,40}$');
final _hashPattern = RegExp(r'^[0-9a-f]{64}$');

bool validBetaCode(String code) => _betaCodePattern.hasMatch(code);

String? serverOrigin(String? apiUrl) {
  if (apiUrl == null) return null;
  final url = Uri.tryParse(apiUrl);
  if (url == null || url.host.isEmpty) return null;
  return '${url.scheme}://${url.host}${url.hasPort ? ':${url.port}' : ''}';
}

List<String> updateFeeds({required String? origin, required String betaCode, required bool beta}) => [
      githubUpdateFeed,
      if (origin != null) '$origin/app/latest.json',
      if (origin != null && beta && validBetaCode(betaCode)) '$origin/app/beta-$betaCode/latest.json',
    ];

class UpdateInfo {
  const UpdateInfo({required this.build, required this.version, required this.url, required this.sha256, this.notes = ''});
  final int build;
  final String version;
  final String url;
  final String sha256;
  final String notes;

  static UpdateInfo? tryParse(String raw) {
    try {
      final j = jsonDecode(raw);
      if (j is! Map) return null;
      final build = (j['build'] as num?)?.toInt();
      final url = j['url'] as String?;
      final hash = (j['sha256'] as String?)?.toLowerCase();
      if (build == null || url == null || hash == null || !_hashPattern.hasMatch(hash)) return null;
      final uri = Uri.tryParse(url);
      if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
      return UpdateInfo(build: build, version: j['version'] as String? ?? '', url: url, sha256: hash, notes: j['notes'] as String? ?? '');
    } catch (_) {
      return null;
    }
  }
}

typedef UpdateLookup = ({UpdateInfo? info, bool reached});

class UpdateChecker {
  UpdateChecker({HttpClient Function()? factory}) : _factory = factory ?? HttpClient.new;

  static const _timeout = Duration(seconds: 8);

  final HttpClient Function() _factory;

  Future<String?> _get(String url) async {
    final client = _factory();
    try {
      final request = await client.getUrl(Uri.parse(url)).timeout(_timeout);
      final response = await request.close().timeout(_timeout);
      if (response.statusCode != 200) {
        await response.drain<void>();
        return null;
      }
      return await response.transform(utf8.decoder).join().timeout(_timeout);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<UpdateLookup> latest(List<String> feeds, {required int current}) async {
    final raws = await Future.wait(feeds.map(_get));
    UpdateInfo? best;
    var reached = false;
    for (final raw in raws) {
      if (raw == null) continue;
      reached = true;
      final info = UpdateInfo.tryParse(raw);
      if (info != null && info.build > current && (best == null || info.build > best.build)) best = info;
    }
    return (info: best, reached: reached);
  }
}

enum UpdateStage { idle, checking, upToDate, available, downloading, failed }

class UpdateState {
  const UpdateState({this.stage = UpdateStage.idle, this.info, this.progress = 0, this.message = ''});
  final UpdateStage stage;
  final UpdateInfo? info;
  final double progress;
  final String message;

  bool get pending => info != null && (stage == UpdateStage.available || stage == UpdateStage.downloading || stage == UpdateStage.failed);
}

class UpdateService extends ValueNotifier<UpdateState> {
  UpdateService({
    required this.native,
    required this.prefs,
    required this.apiUrl,
    UpdateChecker? checker,
    Future<Directory> Function()? cacheDir,
    HttpClient Function()? httpFactory,
  })  : checker = checker ?? UpdateChecker(),
        _cacheDir = cacheDir ?? getTemporaryDirectory,
        _httpFactory = httpFactory ?? HttpClient.new,
        super(const UpdateState());

  static const _maxBytes = 200 * 1024 * 1024;

  final NativeBridge native;
  final ValueListenable<Prefs> prefs;
  final String? apiUrl;
  final UpdateChecker checker;
  final Future<Directory> Function() _cacheDir;
  final HttpClient Function() _httpFactory;
  int current = 0;

  bool get _busy => value.stage == UpdateStage.checking || value.stage == UpdateStage.downloading;

  Future<void> check({bool manual = false}) async {
    if (_busy) return;
    if (!native.available) {
      if (manual) value = const UpdateState(stage: UpdateStage.failed, message: 'Обновление работает только на Android');
      return;
    }
    current = await native.buildNumber();
    if (current <= 0) return;
    final previous = value;
    if (manual) value = const UpdateState(stage: UpdateStage.checking);
    final p = prefs.value;
    final lookup = await checker.latest(updateFeeds(origin: serverOrigin(apiUrl), betaCode: p.betaCode, beta: p.betaOn), current: current);
    if (lookup.info != null) {
      value = UpdateState(stage: UpdateStage.available, info: lookup.info);
    } else if (!lookup.reached) {
      value = manual ? const UpdateState(stage: UpdateStage.failed, message: 'Не удалось проверить: нет связи') : previous;
    } else {
      value = manual ? const UpdateState(stage: UpdateStage.upToDate) : const UpdateState();
    }
  }

  Future<void> install() async {
    final info = value.info;
    if (info == null || _busy) return;
    value = UpdateState(stage: UpdateStage.downloading, info: info);
    try {
      final dir = Directory('${(await _cacheDir()).path}/updates');
      if (dir.existsSync()) dir.deleteSync(recursive: true);
      dir.createSync(recursive: true);
      final file = File('${dir.path}/moy-donntu-${info.build}.apk');
      await _download(info, file);
      final status = await native.installUpdate(file.path, info.sha256);
      switch (status) {
        case 'started':
          value = UpdateState(stage: UpdateStage.available, info: info);
        case 'permission':
          value = UpdateState(stage: UpdateStage.failed, info: info, message: 'Разрешите установку из этого приложения и нажмите «Обновить» ещё раз');
        case 'hash':
          file.deleteSync();
          value = UpdateState(stage: UpdateStage.failed, info: info, message: 'Файл повреждён. Попробуйте ещё раз');
        default:
          value = UpdateState(stage: UpdateStage.failed, info: info, message: 'Не удалось запустить установку');
      }
    } catch (_) {
      value = UpdateState(stage: UpdateStage.failed, info: info, message: 'Не удалось скачать обновление. Проверьте интернет');
    }
  }

  Future<void> _download(UpdateInfo info, File file) async {
    final client = _httpFactory();
    try {
      final request = await client.getUrl(Uri.parse(info.url)).timeout(const Duration(seconds: 20));
      final response = await request.close().timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) throw HttpException('status ${response.statusCode}');
      final total = response.contentLength;
      if (total > _maxBytes) throw const HttpException('too large');
      final sink = file.openWrite();
      var received = 0;
      var shown = 0.0;
      try {
        await for (final chunk in response.timeout(const Duration(seconds: 30))) {
          received += chunk.length;
          if (received > _maxBytes) throw const HttpException('too large');
          sink.add(chunk);
          if (total > 0) {
            final progress = received / total;
            if (progress - shown >= 0.01) {
              shown = progress;
              value = UpdateState(stage: UpdateStage.downloading, info: info, progress: progress);
            }
          }
        }
      } finally {
        await sink.close();
      }
    } finally {
      client.close(force: true);
    }
  }
}

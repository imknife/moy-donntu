import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'background.dart';
import 'loader.dart';

const dataFeed = 'https://raw.githubusercontent.com/imknife/moy-donntu/main/data/';

const feedSchema = 1;

const feedFileLimit = 8 * 1024 * 1024;

const _names = ['seed', 'teachers', 'session'];

final _pathShape = RegExp(r'^[a-z]+-[0-9a-f]{8}\.json$');
final _shaShape = RegExp(r'^[0-9a-f]{64}$');

typedef FeedNote = ({int version, String note});

typedef FeedFile = ({String path, String sha256});

class FeedIndex {
  const FeedIndex({required this.version, required this.files, this.notes = const {}});
  final int version;
  final Map<String, FeedFile> files;
  final Map<String, FeedNote> notes;

  static FeedIndex? tryParse(String raw) {
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      if (j['schema'] != feedSchema) return null;
      final files = <String, FeedFile>{};
      for (final name in _names) {
        final f = (j['files'] as Map<String, dynamic>)[name] as Map<String, dynamic>;
        final path = f['path'] as String, sha = f['sha256'] as String;
        if (!_pathShape.hasMatch(path) || !_shaShape.hasMatch(sha)) return null;
        files[name] = (path: path, sha256: sha);
      }
      return FeedIndex(version: j['version'] as int, files: files, notes: {
        for (final e in ((j['groups'] as Map<String, dynamic>?) ?? const <String, dynamic>{}).entries)
          e.key: (version: (e.value as Map<String, dynamic>)['version'] as int, note: (e.value as Map<String, dynamic>)['note'] as String? ?? ''),
      });
    } catch (_) {
      return null;
    }
  }
}

enum FeedOutcome { unreachable, current, updated }

typedef FeedResult = ({FeedOutcome outcome, SeedBytes? bytes});

String digestOf(List<int> bytes) => sha256.convert(bytes).toString();

bool _readable(SeedBytes bytes) {
  try {
    if (parseStartupSync(bytes, null).groups.isEmpty) return false;
    final first = parseStartupSync(bytes, parseStartupSync(bytes, null).groups.first.code);
    return first.loaded != null && bytes.sessionBook.groups.length <= 2000;
  } catch (_) {
    return false;
  }
}

class DataFeed {
  DataFeed(this.dir, {this.base = dataFeed, HttpClient Function()? factory}) : _factory = factory ?? HttpClient.new;

  static const _timeout = Duration(seconds: 12);

  final Directory dir;
  final String base;
  final HttpClient Function() _factory;

  File _file(String name) => File('${dir.path}${Platform.pathSeparator}$name');

  Future<Uint8List?> _get(String path, {int limit = feedFileLimit}) async {
    final client = _factory();
    try {
      final request = await client.getUrl(Uri.parse('$base$path')).timeout(_timeout);
      final response = await request.close().timeout(_timeout);
      if (response.statusCode != 200) return null;
      final out = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(_timeout)) {
        out.add(chunk);
        if (out.length > limit) return null;
      }
      return out.takeBytes();
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<SeedBytes> read(SeedBytes bundled) async {
    try {
      final index = FeedIndex.tryParse(await _file('index.json').readAsString());
      if (index == null || index.version <= bundled.version) return bundled;
      final parts = <String, Uint8List>{};
      for (final e in index.files.entries) {
        parts[e.key] = await _file(e.value.path).readAsBytes();
      }
      return _assemble(index, parts);
    } catch (_) {
      return bundled;
    }
  }

  SeedBytes _assemble(FeedIndex index, Map<String, Uint8List> parts) =>
      SeedBytes(parts['seed']!, parts['teachers']!, session: parts['session'], version: index.version, notes: index.notes);

  Future<FeedResult> update(SeedBytes current) async {
    final raw = await _get('index.json', limit: 512 * 1024);
    if (raw == null) return (outcome: FeedOutcome.unreachable, bytes: null);
    final text = utf8.decode(raw, allowMalformed: true);
    final index = FeedIndex.tryParse(text);
    if (index == null || index.version <= current.version) return (outcome: FeedOutcome.current, bytes: null);
    final have = <String, Uint8List?>{'seed': current.seed, 'teachers': current.teachers, 'session': current.session};
    final parts = <String, Uint8List>{};
    for (final e in index.files.entries) {
      final own = have[e.key];
      final data = own != null && digestOf(own) == e.value.sha256 ? own : await _get(e.value.path);
      if (data == null || digestOf(data) != e.value.sha256) return (outcome: FeedOutcome.unreachable, bytes: null);
      parts[e.key] = data;
    }
    final next = _assemble(index, parts);
    if (!await runInBackground(() => _readable(next))) return (outcome: FeedOutcome.current, bytes: null);
    await _store(index, parts, text);
    return (outcome: FeedOutcome.updated, bytes: next);
  }

  Future<void> _store(FeedIndex index, Map<String, Uint8List> parts, String text) async {
    try {
      await dir.create(recursive: true);
      for (final e in index.files.entries) {
        await _file(e.value.path).writeAsBytes(parts[e.key]!, flush: true);
      }
      final temp = _file('index.json.tmp');
      await temp.writeAsString(text, flush: true);
      await temp.rename(_file('index.json').path);
      final keep = {'index.json', for (final f in index.files.values) f.path};
      await for (final entity in dir.list()) {
        if (entity is File && !keep.contains(entity.uri.pathSegments.last)) await entity.delete();
      }
    } on FileSystemException {
      return;
    }
  }
}

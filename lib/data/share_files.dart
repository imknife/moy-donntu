import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

typedef ShareFile = ({String name, String mime, Uint8List bytes});

abstract class Sharing {
  Future<void> text(String text, {String? title});
  Future<void> files(List<ShareFile> files);
  Future<String> save(ShareFile file);
}

class PlatformSharing implements Sharing {
  const PlatformSharing();

  @override
  Future<void> text(String text, {String? title}) async => SharePlus.instance.share(ShareParams(text: text, title: title));

  @override
  Future<String> save(ShareFile file) async {
    final dir = Directory('${(await getTemporaryDirectory()).path}${Platform.pathSeparator}share_plus');
    await dir.create(recursive: true);
    final target = File('${dir.path}${Platform.pathSeparator}${file.name}');
    await target.writeAsBytes(file.bytes, flush: true);
    return target.path;
  }

  @override
  Future<void> files(List<ShareFile> files) async {
    final saved = [for (final f in files) XFile(await save(f), mimeType: f.mime, name: f.name)];
    await SharePlus.instance.share(ShareParams(files: saved));
  }
}

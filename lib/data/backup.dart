import 'dart:convert';

const _app = 'donntu';

String backupText(Map<String, String> data) => jsonEncode({'app': _app, 'version': 1, 'data': data});

Map<String, String>? parseBackup(String text) {
  try {
    final root = jsonDecode(text);
    if (root is! Map || root['app'] != _app || root['data'] is! Map) return null;
    final out = <String, String>{};
    for (final entry in (root['data'] as Map).entries) {
      final value = entry.value;
      if (value is! String) return null;
      if (entry.key != 'name') jsonDecode(value);
      out[entry.key as String] = value;
    }
    return out.isEmpty ? null : out;
  } on FormatException {
    return null;
  }
}

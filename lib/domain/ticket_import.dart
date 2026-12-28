import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'exam_topics.dart';

const importLimit = 300;

const importFileLimit = 12 * 1024 * 1024;

const _entryLimit = 24 * 1024 * 1024;

typedef TicketDraft = ({String title, String answer});

final _numbered = RegExp(r'^\s*(?:(?:билет|вопрос)\s*)?(?:№\s*)?(\d{1,3})\s*(?:[.):]|\s[-–—]|$)\s*', caseSensitive: false);
final _named = RegExp(r'^\s*(?:билет|вопрос)\s*(?:№\s*)?\d{1,3}\s*[.):–—-]?\s*', caseSensitive: false);
final _answerMark = RegExp(r'^\s*ответ\s*[:.–—-]\s*', caseSensitive: false);

class TicketFileError implements Exception {
  const TicketFileError(this.message);
  final String message;
}

RegExp? _splitter(List<String> lines) {
  final numbers = [for (final l in lines) if (_named.hasMatch(l)) l];
  if (numbers.length >= 2) return _named;
  var expected = 0;
  var hits = 0;
  for (final line in lines) {
    final n = int.tryParse(_numbered.firstMatch(line)?[1] ?? '');
    if (n == null) continue;
    if (n == expected + 1 || (hits == 0 && n <= 1)) {
      expected = n;
      hits++;
    }
  }
  return hits >= 2 ? _numbered : null;
}

String _cut(String text, int limit) => text.length > limit ? text.substring(0, limit).trimRight() : text;

final _section = RegExp(r'^\s*(?:раздел|тема|модуль|часть|блок|глава|теоретическ|практическ)', caseSensitive: false);

int? _numberOf(String line) => int.tryParse(_numbered.firstMatch(line)?[1] ?? '');

bool _opens(List<String> lines, int at, int expected, List<String> body) {
  final number = _numberOf(lines[at]);
  if (number == null) return false;
  if (number == expected) return true;
  final later = {for (final l in lines.skip(at + 1)) ?_numberOf(l)};
  if (later.contains(expected)) return false;
  if (number > expected) return number - expected <= 3 && (body.isEmpty || later.contains(number + 1));
  if (number != 1 || at == 0) return false;
  final answered = body.any(_answerMark.hasMatch);
  return _section.hasMatch(lines[at - 1]) || (lines[at - 1].isEmpty && !answered);
}

TicketDraft _draft(String title, List<String> body) {
  final answer = body.join('\n').replaceFirst(_answerMark, '').trim();
  return title.length > topicLimit
      ? (title: _cut(title, topicLimit), answer: _cut([title.substring(topicLimit).trim(), answer].join('\n').trim(), answerLimit))
      : (title: title, answer: _cut(answer, answerLimit));
}

List<TicketDraft> parseTickets(String text) {
  final lines = [for (final l in text.replaceAll('\r', '').split('\n')) l.trimRight()];
  final splitter = _splitter(lines);
  if (splitter == null) return [for (final t in topicLines(text).take(importLimit)) (title: t, answer: '')];
  final out = <({String title, List<String> body})>[];
  var expected = 1;
  var listed = false;
  for (final (i, line) in lines.indexed) {
    final match = splitter.firstMatch(line);
    if (match != null && (splitter == _named || out.isEmpty || _opens(lines, i, expected, out.last.body))) {
      if (splitter == _numbered) {
        expected = _numberOf(line)! + 1;
        if (out.isNotEmpty && out.last.body.isNotEmpty && _section.hasMatch(out.last.body.last)) out.last.body.removeLast();
      }
      out.add((title: line.substring(match.end).trim(), body: []));
      listed = false;
      continue;
    }
    if (out.isEmpty || line.trim().isEmpty) continue;
    final numbered = splitter == _named && _numberOf(line) != null;
    if (out.last.title.isEmpty) {
      out.last = (title: line.trim(), body: out.last.body);
      listed = numbered;
    } else if (listed && numbered && out.last.body.isEmpty) {
      out.last = (title: '${out.last.title} ${line.trim()}', body: out.last.body);
    } else {
      out.last.body.add(line.trim());
    }
  }
  return [
    for (final t in out.take(importLimit))
      if (t.title.isNotEmpty) _draft(t.title, t.body),
  ];
}

List<ExamTopic> addDrafts(List<ExamTopic> all, String subject, List<TicketDraft> drafts, String idBase) {
  final byTitle = {for (final t in all) if (t.subject == subject) t.title.toLowerCase(): t};
  final answers = <String, String>{};
  final fresh = <ExamTopic>[];
  for (final (i, d) in drafts.indexed) {
    final key = d.title.toLowerCase();
    final known = byTitle[key];
    if (known == null) {
      final topic = ExamTopic(id: '$idBase-$i', subject: subject, title: d.title, answer: d.answer);
      byTitle[key] = topic;
      fresh.add(topic);
    } else if (known.answer.isEmpty && d.answer.isNotEmpty) {
      answers[known.id] = d.answer;
    }
  }
  return [for (final t in all) answers.containsKey(t.id) ? t.copyWith(answer: answers[t.id]) : t, ...fresh];
}

String ticketFileText(String name, Uint8List bytes) {
  if (bytes.length > importFileLimit) throw const TicketFileError('Файл слишком большой');
  final lower = name.toLowerCase();
  if (lower.endsWith('.docx') || (bytes.length > 3 && bytes[0] == 0x50 && bytes[1] == 0x4B)) return _docxText(bytes);
  if (lower.endsWith('.doc') || lower.endsWith('.pdf')) throw const TicketFileError('Подойдёт файл .docx или .txt');
  return _plain(bytes);
}

String _plain(Uint8List bytes) {
  if (bytes.length > 1 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
    return String.fromCharCodes([for (var i = 2; i + 1 < bytes.length; i += 2) bytes[i] | bytes[i + 1] << 8]);
  }
  try {
    final text = utf8.decode(bytes);
    return text.startsWith('\uFEFF') ? text.substring(1) : text;
  } on FormatException {
    return String.fromCharCodes([for (final b in bytes) _cp1251(b)]);
  }
}

int _cp1251(int b) => switch (b) {
      < 0x80 => b,
      >= 0xC0 => 0x410 + b - 0xC0,
      0xA8 => 0x401,
      0xB8 => 0x451,
      0xB9 => 0x2116,
      0xAB || 0xBB || 0xA0 => b,
      0x96 => 0x2013,
      0x97 => 0x2014,
      0x85 => 0x2026,
      0x93 => 0x201C,
      0x94 => 0x201D,
      _ => 0x20,
    };

String _docxText(Uint8List bytes) {
  final Uint8List? raw;
  try {
    raw = _zipEntry(bytes, 'word/document.xml');
  } catch (_) {
    throw const TicketFileError('Файл не открылся');
  }
  if (raw == null) throw const TicketFileError('Файл не открылся');
  final body = utf8.decode(raw, allowMalformed: true);
  final out = <String>[];
  var number = 0;
  for (final p in RegExp(r'<w:p[ >].*?</w:p>', dotAll: true).allMatches(body)) {
    final xml = p[0]!;
    final text = [
      for (final t in RegExp(r'<w:t(?:\s[^>]*)?>([^<]*)</w:t>|<w:(tab|br)(?:\s[^>]*)?/>').allMatches(xml)) t[1] == null ? (t[2] == 'br' ? '\n' : ' ') : _unescape(t[1]!),
    ].join().trim();
    if (text.isEmpty) continue;
    final listed = xml.contains('<w:numPr>') && !RegExp(r'<w:numId w:val="0"').hasMatch(xml);
    final level = int.tryParse(RegExp(r'<w:ilvl w:val="(\d+)"').firstMatch(xml)?[1] ?? '') ?? 0;
    out.add(listed && level == 0 && !_numbered.hasMatch(text) ? '${++number}. $text' : text);
  }
  return out.join('\n');
}

String _unescape(String text) => text
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAllMapped(RegExp(r'&#(\d{1,6});'), (m) => String.fromCharCode(int.parse(m[1]!)))
    .replaceAll('&amp;', '&');

Uint8List? _zipEntry(Uint8List bytes, String name) {
  final data = ByteData.sublistView(bytes);
  var end = -1;
  for (var i = bytes.length - 22; i >= 0 && i > bytes.length - 66000; i--) {
    if (data.getUint32(i, Endian.little) == 0x06054b50) {
      end = i;
      break;
    }
  }
  if (end < 0) return null;
  final count = data.getUint16(end + 10, Endian.little);
  var at = data.getUint32(end + 16, Endian.little);
  for (var i = 0; i < count; i++) {
    if (data.getUint32(at, Endian.little) != 0x02014b50) return null;
    final method = data.getUint16(at + 10, Endian.little);
    final packed = data.getUint32(at + 20, Endian.little);
    final size = data.getUint32(at + 24, Endian.little);
    final nameLength = data.getUint16(at + 28, Endian.little);
    final extra = data.getUint16(at + 30, Endian.little), comment = data.getUint16(at + 32, Endian.little);
    final local = data.getUint32(at + 42, Endian.little);
    if (utf8.decode(bytes.sublist(at + 46, at + 46 + nameLength), allowMalformed: true) == name) {
      if (size > _entryLimit) return null;
      final start = local + 30 + data.getUint16(local + 26, Endian.little) + data.getUint16(local + 28, Endian.little);
      final content = bytes.sublist(start, start + packed);
      return method == 0 ? content : _inflate(content);
    }
    at += 46 + nameLength + extra + comment;
  }
  return null;
}

Uint8List _inflate(Uint8List packed) {
  final out = BytesBuilder(copy: false);
  final filter = RawZLibFilter.inflateFilter(raw: true)..process(packed, 0, packed.length);
  for (var part = filter.processed(end: false); part != null; part = filter.processed(end: false)) {
    out.add(part);
    if (out.length > _entryLimit) throw const FormatException();
  }
  return out.takeBytes();
}

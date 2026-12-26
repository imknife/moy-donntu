import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../domain/schedule.dart';
import '../domain/schedule_share.dart';
import '../domain/session_result.dart';
import '../domain/time_utils.dart';
import 'theme.dart';
import 'type_settings.dart';

const double shareWidth = 1080;
const double shareMaxHeight = 2400;
const double _side = 48;
const double _pad = 36;
const double _timeColumn = 170;

class _Row {
  _Row(DayLesson it, Map<String, String> names, Pal pal)
      : start = _text(shortTime(it.bell.start), 34, FontWeight.w600, pal.text, _timeColumn),
        end = _text(shortTime(it.bell.end), 28, FontWeight.w400, pal.muted, _timeColumn),
        subject = _text(it.lesson.subject, 34, FontWeight.w500, pal.text, _bodyWidth),
        details = _text(_detailsOf(it, names), 28, FontWeight.w400, pal.muted, _bodyWidth),
        tone = pal.kindTone(it.lesson.kind)?.$1 ?? pal.axis;
  final TextPainter start, end, subject, details;
  final Color tone;

  static const double _bodyWidth = shareWidth - 2 * _side - 2 * _pad - _timeColumn;

  static String _detailsOf(DayLesson it, Map<String, String> names) => [
        kindLabel[it.lesson.kind] ?? 'Занятие',
        if (roomsLabel(it.lesson) != noRoomLabel) 'ауд. ${roomsLabel(it.lesson)}',
        if (it.lesson.teachers.isNotEmpty) teachersLabel(it.lesson, names) else if (it.lesson.stream.isNotEmpty) [for (final g in it.lesson.stream) g.code].join(', '),
      ].join(' · ');

  double get height => 2 * 24 + math.max(start.height + 4 + end.height, subject.height + 6 + details.height);

  void paint(Canvas canvas, double top) {
    const left = _side + _pad;
    canvas.drawRRect(RRect.fromLTRBR(_side + 12, top + 26, _side + 18, top + height - 26, const Radius.circular(3)), Paint()..color = tone);
    start.paint(canvas, Offset(left, top + 24));
    end.paint(canvas, Offset(left, top + 24 + start.height + 4));
    subject.paint(canvas, Offset(left + _timeColumn, top + 24));
    details.paint(canvas, Offset(left + _timeColumn, top + 24 + subject.height + 6));
  }
}

class _Day {
  _Day(ShareDay day, Map<String, String> names, Pal pal)
      : label = _text('${dayNames[isoDay(day.date)]}, ${formatDayDate(day.date)}', 32, FontWeight.w600, pal.text, shareWidth - 2 * _side),
        rows = [for (final it in day.items) _Row(it, names, pal)];
  final TextPainter label;
  final List<_Row> rows;

  double get card => rows.fold(0, (sum, r) => sum + r.height);

  double get height => 36 + label.height + 18 + card;
}

TextPainter _text(String text, double size, FontWeight weight, Color color, double width) => TextPainter(
      text: TextSpan(text: text, style: TextStyle(fontFamily: TypeSettings.family, fontSize: size, height: 1.25, fontWeight: weight, color: color)),
      textDirection: TextDirection.ltr,
      maxLines: 4,
      ellipsis: '…',
    )..layout(maxWidth: width);

List<List<_Day>> _pages(List<_Day> days, double header) {
  final pages = <List<_Day>>[[]];
  var used = header;
  for (final day in days) {
    if (pages.last.isNotEmpty && used + day.height + _side > shareMaxHeight) {
      pages.add([]);
      used = header;
    }
    pages.last.add(day);
    used += day.height;
  }
  return pages;
}

Future<List<Uint8List>> shareImages({required String title, required String range, required List<ShareDay> days, required Map<String, String> names, Pal pal = Pal.light}) async {
  final head = _text(title, 56, FontWeight.w600, pal.text, shareWidth - 2 * _side);
  final sub = _text(range, 32, FontWeight.w400, pal.muted, shareWidth - 2 * _side);
  final header = _side + head.height + 8 + sub.height;
  final out = <Uint8List>[];
  for (final page in _pages([for (final d in days) _Day(d, names, pal)], header)) {
    final height = math.max(header + page.fold(0.0, (sum, d) => sum + d.height) + _side, shareWidth);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..drawRect(Rect.fromLTWH(0, 0, shareWidth, height), Paint()..color = pal.background);
    head.paint(canvas, const Offset(_side, _side));
    sub.paint(canvas, Offset(_side, _side + head.height + 8));
    var top = header;
    for (final day in page) {
      day.label.paint(canvas, Offset(_side, top + 36));
      final cardTop = top + 36 + day.label.height + 18;
      canvas.drawRRect(RRect.fromLTRBR(_side, cardTop, shareWidth - _side, cardTop + day.card, const Radius.circular(32)), Paint()..color = pal.surface);
      var rowTop = cardTop;
      for (final row in day.rows) {
        if (rowTop > cardTop) canvas.drawRect(Rect.fromLTRB(_side + _pad, rowTop - 1, shareWidth - _side - _pad, rowTop + 1), Paint()..color = pal.hairline);
        row.paint(canvas, rowTop);
        rowTop += row.height;
      }
      top += day.height;
    }
    out.add(await _png(recorder, height));
  }
  return out;
}

Future<Uint8List> resultImage({required String title, required String note, required String? average, required List<ResultRow> rows, Pal pal = Pal.light}) async {
  const width = shareWidth - 2 * _side;
  const markWidth = 260.0;
  final head = _text(title, 56, FontWeight.w600, pal.text, width);
  final sub = _text(note, 32, FontWeight.w400, pal.muted, width);
  final figure = average == null ? null : _text(average, 140, FontWeight.w600, pal.link, width);
  final caption = average == null ? null : _text('Средний балл', 32, FontWeight.w400, pal.muted, width);
  final lines = [
    for (final r in rows)
      (
        subject: _text(r.subject, 34, FontWeight.w500, pal.text, width - 2 * _pad - markWidth),
        kind: _text(kindLabel[r.kind] ?? '', 28, FontWeight.w400, pal.muted, width - 2 * _pad - markWidth),
        mark: _text(markLabel(r.kind, r.mark!), r.kind == 'credit' ? 32 : 52, FontWeight.w600, pal.text, markWidth),
      ),
  ];
  double lineHeight(({TextPainter subject, TextPainter kind, TextPainter mark}) l) => 48 + math.max(l.subject.height + 4 + l.kind.height, l.mark.height);
  final card = lines.fold(0.0, (sum, l) => sum + lineHeight(l));
  final top = _side + head.height + 8 + sub.height + 24;
  final figureHeight = figure == null ? 0.0 : figure.height + caption!.height + 32;
  final height = math.max(top + figureHeight + card + _side, shareWidth);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..drawRect(Rect.fromLTWH(0, 0, shareWidth, height), Paint()..color = pal.background);
  head.paint(canvas, const Offset(_side, _side));
  sub.paint(canvas, Offset(_side, _side + head.height + 8));
  if (figure != null) {
    figure.paint(canvas, Offset(_side, top));
    caption!.paint(canvas, Offset(_side, top + figure.height));
  }
  final cardTop = top + figureHeight;
  canvas.drawRRect(RRect.fromLTRBR(_side, cardTop, shareWidth - _side, cardTop + card, const Radius.circular(40)), Paint()..color = pal.surface);
  var rowTop = cardTop;
  for (final l in lines) {
    if (rowTop > cardTop) canvas.drawRect(Rect.fromLTRB(_side + _pad, rowTop - 1, shareWidth - _side - _pad, rowTop + 1), Paint()..color = pal.hairline);
    l.subject.paint(canvas, Offset(_side + _pad, rowTop + 24));
    l.kind.paint(canvas, Offset(_side + _pad, rowTop + 24 + l.subject.height + 4));
    l.mark.paint(canvas, Offset(shareWidth - _side - _pad - l.mark.width, rowTop + (lineHeight(l) - l.mark.height) / 2));
    rowTop += lineHeight(l);
  }
  return _png(recorder, height);
}

Future<Uint8List> _png(ui.PictureRecorder recorder, double height) async {
  final picture = recorder.endRecording();
  final image = await picture.toImage(shareWidth.toInt(), height.ceil());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}

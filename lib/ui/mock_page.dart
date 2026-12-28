import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/exam_topics.dart';
import '../domain/study_log.dart';
import 'common.dart';
import 'scope.dart';
import 'theme.dart';
import 'tickets_page.dart';
import 'widgets.dart';

enum _Stage { answer, check, result }

class MockPage extends StatefulWidget {
  const MockPage({super.key, required this.subject, this.random});
  final String subject;
  final Random? random;

  @override
  State<MockPage> createState() => _MockPageState();
}

class _MockPageState extends State<MockPage> {
  late final Random _random = widget.random ?? Random();
  _Stage _stage = _Stage.answer;
  List<String> _ids = const [];
  final Map<String, bool> _known = {};
  DateTime? _end;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ids.isEmpty) _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    final pool = topicsOf(context.app.store.topics.value, widget.subject)..shuffle(_random);
    if (pool.isEmpty) return;
    _ids = [for (final t in pool.take(mockSize)) t.id];
    _known.clear();
    _stage = _Stage.answer;
    _end = DateTime.now().add(const Duration(minutes: mockMinutes));
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!DateTime.now().isBefore(_end!)) {
        HapticFeedback.heavyImpact();
        _finish();
      } else if (mounted) {
        setState(() {});
      }
    });
  }

  void _finish() {
    _timer?.cancel();
    if (mounted) setState(() => _stage = _Stage.check);
  }

  void _rate(ExamTopic topic, bool knows) {
    final app = context.app;
    HapticFeedback.selectionClick();
    setState(() {
      _known[topic.id] = knows;
      if (_ids.every(_known.containsKey)) _stage = _Stage.result;
    });
    if (_stage != _Stage.result) return;
    final today = app.clock.value.today;
    app.store.setTopics([for (final t in app.store.topics.value) _known.containsKey(t.id) ? t.rated(_known[t.id]!, today) : t]);
  }

  String get _left {
    final seconds = max(0, (_end!.difference(DateTime.now()).inMilliseconds / 1000).ceil());
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.pal;
    final topics = topicsOf(app.store.topics.value, widget.subject);
    final byId = {for (final t in topics) t.id: t};
    final drawn = [for (final id in _ids) ?byId[id]];
    final right = _known.values.where((v) => v).length;
    return PageScaffold(
      title: 'Пробный экзамен',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: Row(children: [
            Expanded(child: Text(widget.subject, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.caption.copyWith(color: c.muted))),
            if (_stage == _Stage.answer && _end != null) Text(_left, style: T.heading.copyWith(color: c.link)),
          ]),
        ),
        if (topics.isEmpty)
          EmptyBox(icon: 'ticket', title: 'Билетов пока нет', actionLabel: 'К предмету', onAction: () => Navigator.of(context).maybePop())
        else
          ...switch (_stage) {
            _Stage.answer => [
                for (final (i, t) in drawn.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SurfaceCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (drawn.length > 1) Text('Вопрос ${i + 1}', style: T.captionSemi.copyWith(color: c.muted)),
                        SizedBox(width: double.infinity, child: Text(t.title, style: T.heading.copyWith(color: c.text))),
                      ]),
                    ),
                  ),
                const VGap(4),
                PrimaryButton(label: 'Проверить', onTap: _finish),
              ],
            _Stage.check => [
                for (final t in drawn)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SurfaceCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(width: double.infinity, child: Text(t.title, style: T.heading.copyWith(color: c.text))),
                        const SizedBox(height: 8),
                        Text(t.answer.isEmpty ? 'Ответ ещё не записан' : t.answer, style: T.body.copyWith(color: t.answer.isEmpty ? c.muted : c.text)),
                        const SizedBox(height: 14),
                        Row(children: [
                          Expanded(child: RateButton(label: 'Не знаю', color: _known[t.id] == false ? c.segmentOn : c.background, ink: _known[t.id] == false ? c.segmentOnText : c.text, onTap: () => _rate(t, false))),
                          const SizedBox(width: 8),
                          Expanded(child: RateButton(label: 'Знаю', color: _known[t.id] == true ? c.segmentOn : c.background, ink: _known[t.id] == true ? c.segmentOnText : c.text, onTap: () => _rate(t, true))),
                        ]),
                      ]),
                    ),
                  ),
              ],
            _Stage.result => [
                SurfaceCard(
                  padding: const EdgeInsets.all(20),
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('$right из ${_known.length}', style: T.numeral.copyWith(color: c.text)),
                      const SizedBox(height: 6),
                      Text('Знаю', style: T.subject.copyWith(color: c.muted)),
                    ]),
                  ),
                ),
                const VGap(12),
                PrimaryButton(label: 'Ещё раз', onTap: () => setState(_start)),
                const VGap(8),
                PrimaryButton(label: 'Повторить билеты', secondary: true, onTap: () => context.open('cards', {'subject': widget.subject})),
              ],
          },
      ],
    );
  }
}

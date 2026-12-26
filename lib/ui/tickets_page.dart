import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_controller.dart';
import '../domain/exam_topics.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'derived.dart';
import 'icons.dart';
import 'scope.dart';
import 'session_page.dart';
import 'sheet.dart';
import 'theme.dart';
import 'type_settings.dart';

const ticketTimers = [0, 10, 20, 30];

void saveTopic(AppController app, ExamTopic topic) => app.store.setTopics([for (final t in app.store.topics.value) t.id == topic.id ? topic : t]);

Future<void> showTopicSheet(BuildContext context, ExamTopic topic) {
  final app = context.app;
  return showAppSheet<void>(context, title: 'Билет', builder: (_) => _TopicBody(app: app, topic: topic));
}

class _TopicBody extends StatefulWidget {
  const _TopicBody({required this.app, required this.topic});
  final AppController app;
  final ExamTopic topic;

  @override
  State<_TopicBody> createState() => _TopicBodyState();
}

class _TopicBodyState extends State<_TopicBody> {
  late final TextEditingController _title = TextEditingController(text: widget.topic.title);
  late final TextEditingController _answer = TextEditingController(text: widget.topic.answer);

  @override
  void dispose() {
    _title.dispose();
    _answer.dispose();
    super.dispose();
  }

  void _save() {
    String cut(String text, int limit) => text.length > limit ? text.substring(0, limit) : text;
    final current = widget.app.store.topics.value.where((t) => t.id == widget.topic.id).firstOrNull ?? widget.topic;
    saveTopic(widget.app, current.copyWith(title: cut(_title.text.trim(), topicLimit), answer: cut(_answer.text.trim(), answerLimit)));
    Navigator.of(context).pop();
  }

  Future<void> _remove() async {
    if (!await confirm(context, title: 'Удалить билет?', text: widget.topic.title)) return;
    final store = widget.app.store;
    store.setTopics([for (final t in store.topics.value) if (t.id != widget.topic.id) t]);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SheetField(controller: _title, hint: 'Вопрос', lines: 3, onChanged: () => setState(() {})),
      const SheetLabel('Ответ'),
      SheetField(controller: _answer, hint: 'Коротко, своими словами', lines: 10),
      const SizedBox(height: 20),
      SheetButton(label: 'Сохранить', enabled: _title.text.trim().isNotEmpty, onTap: _save),
      Tap(label: 'Удалить билет', onTap: _remove, child: Container(height: 48, alignment: Alignment.center, child: Text('Удалить билет'.cased, style: T.captionSemi.copyWith(color: c.danger)))),
    ]);
  }
}

class _TopicCard extends StatelessWidget {
  const _TopicCard({super.key, required this.topic, required this.open, required this.onOpen});
  final ExamTopic topic;
  final bool open;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 260),
      padding: const EdgeInsets.all(20),
      decoration: surfaceDecoration(c, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(topic.title, style: T.lessonTitle.copyWith(color: c.text)),
        const SizedBox(height: 16),
        if (!open)
          Tap(label: 'Показать ответ', onTap: onOpen, child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text('Показать ответ', style: T.subject.copyWith(color: c.link))))
        else ...[
          Text(topic.answer.isEmpty ? 'Ответ ещё не записан' : topic.answer, style: T.body.copyWith(color: topic.answer.isEmpty ? c.muted : c.text)),
          Tap(label: 'Изменить ответ', onTap: () => showTopicSheet(context, topic), child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(topic.answer.isEmpty ? 'Записать' : 'Изменить', style: T.captionSemi.copyWith(color: c.link)))),
        ],
      ]),
    );
  }
}

class CardsPage extends StatefulWidget {
  const CardsPage({super.key, required this.subject});
  final String subject;

  @override
  State<CardsPage> createState() => _CardsPageState();
}

class _CardsPageState extends State<CardsPage> {
  List<String>? _queue;
  final Set<String> _known = {};
  int _total = 0;
  bool _open = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_queue == null) _start(all: false);
  }

  void _start({required bool all}) {
    final app = context.app;
    final topics = topicsOf(app.store.topics.value, widget.subject);
    final waiting = reviewQueue(topics, app.clock.value.today);
    _queue = [for (final t in all ? topics : waiting) t.id];
    _known.clear();
    _total = _queue!.length;
    _open = false;
  }

  void _answer(ExamTopic topic, bool knows) {
    final app = context.app;
    HapticFeedback.selectionClick();
    saveTopic(app, topic.rated(knows, app.clock.value.today));
    setState(() {
      _queue = afterAnswer(_queue!, knows);
      if (knows) _known.add(topic.id);
      _open = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.pal;
    return ValueListenableBuilder(
      valueListenable: app.store.topics,
      builder: (context, all, _) {
        final topics = topicsOf(all, widget.subject);
        final byId = {for (final t in topics) t.id: t};
        final left = [for (final id in _queue!) if (byId.containsKey(id)) id];
        final topic = left.isEmpty ? null : byId[left.first];
        return PageScaffold(
          title: 'Повторение',
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Row(children: [
                Expanded(child: Text(widget.subject, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.caption.copyWith(color: c.muted))),
                if (topic != null) Text('${_known.length} из $_total', style: T.captionSemi.copyWith(color: c.text)),
              ]),
            ),
            if (topics.isEmpty)
              EmptyBox(icon: 'cards', title: 'Билетов пока нет', actionLabel: 'К предмету', onAction: () => Navigator.of(context).maybePop())
            else if (topic == null)
              EmptyBox(
                icon: 'check',
                title: _total == 0 ? 'На сегодня повторять нечего' : 'Готово, ${_known.length} из $_total знаю',
                actionLabel: 'Повторить все',
                onAction: () => setState(() => _start(all: true)),
              )
            else ...[
              _TopicCard(key: ValueKey(topic.id), topic: topic, open: _open, onOpen: () => setState(() => _open = true)),
              const VGap(12),
              Row(children: [
                Expanded(child: _RateButton(label: 'Не знаю', color: c.surface, ink: c.text, onTap: () => _answer(topic, false))),
                const SizedBox(width: 12),
                Expanded(child: _RateButton(label: 'Знаю', color: c.segmentOn, ink: c.segmentOnText, onTap: () => _answer(topic, true))),
              ]),
            ],
          ],
        );
      },
    );
  }
}

class _RateButton extends StatelessWidget {
  const _RateButton({required this.label, required this.color, required this.ink, required this.onTap});
  final String label;
  final Color color;
  final Color ink;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
        label: label,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: color, borderRadius: rounded(16)),
          child: Text(label, style: T.subject.copyWith(color: ink)),
        ),
      );
}

class TicketPage extends StatefulWidget {
  const TicketPage({super.key, required this.subject, this.random});
  final String subject;
  final Random? random;

  @override
  State<TicketPage> createState() => _TicketPageState();
}

class _TicketPageState extends State<TicketPage> {
  late final Random _random = widget.random ?? Random();
  String? _id;
  bool _open = false;
  int _minutes = 0;
  DateTime? _end;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_id == null) _draw();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _draw() {
    final topics = topicsOf(context.app.store.topics.value, widget.subject);
    final pool = [for (final t in topics) if (t.id != _id || topics.length == 1) t];
    if (pool.isEmpty) return;
    _id = pool[_random.nextInt(pool.length)].id;
    _open = false;
    _arm();
  }

  void _arm() {
    _timer?.cancel();
    _end = _minutes == 0 ? null : DateTime.now().add(Duration(minutes: _minutes));
    if (_end == null) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!DateTime.now().isBefore(_end!)) {
        timer.cancel();
        HapticFeedback.heavyImpact();
      }
      if (mounted) setState(() {});
    });
  }

  String get _left {
    final seconds = max(0, (_end!.difference(DateTime.now()).inMilliseconds / 1000).ceil());
    return seconds == 0 ? 'Время вышло' : '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.pal;
    return ValueListenableBuilder(
      valueListenable: app.store.topics,
      builder: (context, all, _) {
        final topic = all.where((t) => t.id == _id).firstOrNull;
        return PageScaffold(
          title: 'Вытянуть билет',
          children: [
            if (topic == null)
              const EmptyBox(icon: 'ticket', title: 'Билетов пока нет')
            else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                child: Row(children: [
                  Expanded(child: Text(widget.subject, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.caption.copyWith(color: c.muted))),
                  if (_end != null) Text(_left, style: T.heading.copyWith(color: c.link)),
                ]),
              ),
              _TopicCard(key: ValueKey(topic.id), topic: topic, open: _open, onOpen: () => setState(() => _open = true)),
              const VGap(12),
              PrimaryButton(label: 'Другой билет', onTap: () => setState(_draw)),
              const SheetLabel('Время на подготовку'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final m in ticketTimers)
                  SheetChip(
                    label: m == 0 ? 'Без таймера' : formatDuration(m),
                    selected: _minutes == m,
                    onTap: () => setState(() {
                      _minutes = m;
                      _arm();
                    }),
                  ),
              ]),
            ],
          ],
        );
      },
    );
  }
}

class TopicRow extends StatelessWidget {
  const TopicRow({super.key, required this.topic, required this.onTap});
  final ExamTopic topic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Row(children: [
      Expanded(
        child: Tap(
          label: topic.title,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.only(left: 16, top: 8, bottom: 8),
              child: Row(children: [
                CheckMark(done: topic.done),
                const SizedBox(width: 12),
                Expanded(child: Text(topic.title, style: T.body.copyWith(color: topic.done ? c.muted : c.text))),
              ]),
            ),
          ),
        ),
      ),
      Tap(
        label: 'Ответ на билет',
        onTap: () => showTopicSheet(context, topic),
        child: SizedBox(width: 48, height: 48, child: Center(child: AppIcon(topic.answer.isEmpty ? 'pencil' : 'note', size: 18, color: topic.answer.isEmpty ? c.muted : c.link))),
      ),
    ]);
  }
}

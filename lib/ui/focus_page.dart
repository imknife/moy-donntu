import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_controller.dart';
import '../data/session_items.dart';
import '../domain/evening.dart';
import '../domain/study_log.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'scope.dart';
import 'settings_group.dart';
import 'sheet.dart';
import 'theme.dart';

List<String> focusSubjects(AppController app) {
  final now = app.clock.value;
  final model = app.model.value;
  return {
    if (model != null)
      for (final x in upcomingSession(model, now.today, now.minute))
        if (x.lesson.lesson.kind != 'consultation') x.lesson.lesson.subject,
    ...app.ownSubjects,
  }.toList();
}

class FocusPage extends StatefulWidget {
  const FocusPage({super.key, this.subject, this.rest = false});
  final String? subject;
  final bool rest;

  @override
  State<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<FocusPage> {
  late final AppController _app;
  late String _subject;
  Timer? _timer;
  bool _rested = true;
  bool _exact = true;
  FocusRun? _last;

  int get _now => _app.clock.now().millisecondsSinceEpoch;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_timer != null) return;
    _app = context.app;
    _rested = !widget.rest;
    unawaited(_readExact());
    _last = _app.store.focus.value;
    _subject = _last?.subject ?? widget.subject ?? focusSubjects(_app).firstOrNull ?? '';
    _app.store.focus.addListener(_onRun);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _app.store.focus.removeListener(_onRun);
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _readExact() async {
    if (!_app.native.available) return;
    final status = await _app.native.status();
    if (mounted && _exact != status.exactAlarms) setState(() => _exact = status.exactAlarms);
  }

  void _onRun() {
    final run = _app.store.focus.value;
    if (run == null) _rested = _last?.rest ?? true;
    _last = run;
    if (mounted) setState(() {});
  }

  void _tick() {
    final run = _app.store.focus.value;
    if (run == null) return;
    if (run.over(_now)) {
      HapticFeedback.heavyImpact();
      _app.store.stopFocus(_now);
    }
    if (mounted) setState(() {});
  }

  Future<void> _start({required bool rest}) async {
    final start = _now;
    final end = start + (rest ? restMinutes : focusMinutes) * 60000;
    _app.store.startFocus(FocusRun(subject: _subject, start: start, end: end, rest: rest));
    await _app.native.requestNotifications();
    await _app.native.scheduleManual(focusId, end, rest ? 'Перерыв закончился' : 'Перерыв $restMinutes минут', _subject, page: 'focus?subject=${Uri.encodeQueryComponent(_subject)}${rest ? '' : '&rest=1'}');
  }

  void _stop() {
    _app.store.stopFocus(_now);
    _app.native.cancelManual(focusId);
  }

  Future<void> _pick() async {
    final options = focusSubjects(_app);
    final i = await showChoiceSheet(context, title: 'Предмет', options: options, selected: options.indexOf(_subject));
    if (i != null) setState(() => _subject = options[i]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final run = _app.store.focus.value;
    final total = (run?.rest ?? !_rested) ? restMinutes : focusMinutes;
    final left = run == null ? total * 60 : math.max(0, ((run.end - _now) / 1000).ceil());
    final study = _app.store.study.value;
    final today = _app.clock.value.today;
    return PageScaffold(
      title: 'Таймер',
      children: [
        SettingsGroup(top: 0, children: [SettingsRow(title: _subject.isEmpty ? 'Выбрать предмет' : _subject, icon: 'lecture', onTap: run == null && focusSubjects(_app).isNotEmpty ? _pick : null)]),
        const VGap(24),
        Center(
          child: Semantics(
            label: 'Осталось ${left ~/ 60} мин ${left % 60} с',
            excludeSemantics: true,
            child: CustomPaint(
              painter: _Ring(value: left / (total * 60), track: c.track, color: (run?.rest ?? false) ? c.muted : c.link),
              child: SizedBox(
                width: 232,
                height: 232,
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  FittedBox(child: Text('${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}', style: T.numeral.copyWith(color: c.text))),
                  const SizedBox(height: 6),
                  Text(run == null ? (_rested ? 'Занятие' : 'Перерыв') : (run.rest ? 'Перерыв' : 'Идёт занятие'), style: T.captionMedium.copyWith(color: c.muted)),
                ]),
              ),
            ),
          ),
        ),
        const VGap(24),
        if (run != null)
          PrimaryButton(label: 'Закончить', secondary: true, onTap: _stop)
        else ...[
          if (!_rested) ...[PrimaryButton(label: 'Перерыв', onTap: () => _start(rest: true)), const VGap(8)],
          PrimaryButton(label: _rested ? 'Начать' : 'Ещё $focusMinutes минут', secondary: !_rested, onTap: () => _start(rest: false)),
        ],
        if (study.isNotEmpty) ...[
          const VGap(20),
          SettingsGroup(top: 0, children: [
            if (!_exact) SettingsRow(icon: 'bell', title: 'Разрешить точный сигнал', onTap: () => _app.native.openSettings('exactAlarms')),
            SettingsRow(title: 'Сегодня', trailing: Text(formatDuration(studiedOn(study, today)), style: T.captionSemi.copyWith(color: c.text))),
            if (_subject.isNotEmpty) SettingsRow(title: _subject, trailing: Text(formatDuration(studiedFor(study, _subject)), style: T.captionSemi.copyWith(color: c.text))),
          ]),
        ],
      ],
    );
  }
}

class _Ring extends CustomPainter {
  const _Ring({required this.value, required this.track, required this.color});
  final double value;
  final Color track;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(7);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, pen..color = track);
    if (value > 0) canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * value.clamp(0.0, 1.0), false, pen..color = color);
  }

  @override
  bool shouldRepaint(_Ring old) => old.value != value || old.track != track || old.color != color;
}

class StudyTimeRow extends StatelessWidget {
  const StudyTimeRow({super.key, required this.subject});
  final String subject;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ListenableBuilder(
      listenable: Listenable.merge([app.store.study, app.store.focus]),
      builder: (context, _) {
        final minutes = studiedFor(app.store.study.value, subject);
        final run = app.store.focus.value;
        final active = run != null && run.subject == subject;
        return SettingsRow(
          icon: 'timer',
          title: 'Таймер подготовки',
          trailing: active || minutes > 0 ? Text(active ? 'Идёт' : formatDuration(minutes), style: T.captionSemi.copyWith(color: active ? context.pal.link : context.pal.muted)) : null,
          onTap: () => context.open('focus', {'subject': subject}),
        );
      },
    );
  }
}

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../domain/season.dart';
import '../domain/year_recap.dart';
import 'awake.dart';
import 'common.dart';
import 'derived.dart';
import 'fox.dart';
import 'fox_actor.dart';
import 'icons.dart';
import 'scope.dart';
import 'sheet.dart';
import 'theme.dart';
import 'year_art.dart';
import 'year_entry.dart';

const _pageSeconds = 6.4;
const _cameraSeconds = 0.8;

class _Beat extends ChangeNotifier {
  void hit() => notifyListeners();
}

class YearPage extends StatefulWidget {
  const YearPage({super.key});

  @override
  State<YearPage> createState() => YearPageState();
}

class YearPageState extends State<YearPage> with SingleTickerProviderStateMixin, Awake {
  late final Ticker _ticker = createTicker(_tick);
  final _Beat _beat = _Beat();
  final FoxActor _fox = FoxActor();
  final ValueNotifier<double> _pull = ValueNotifier(0);
  YearRecap? _recap;
  YearGrades _grades = const YearGrades();
  List<YearPageData> _pages = const [];
  List<YearSet> _sets = const [];
  Size _size = Size.zero;
  Pal? _pal;
  Duration _before = Duration.zero;
  double _time = 0;
  double _seen = 0;
  double _camera = 0;
  double _cameraFrom = 0;
  double _cameraAge = _cameraSeconds;
  int _at = 0;
  bool _held = false;
  bool _marks = false;
  bool _busy = false;

  @visibleForTesting
  int get at => _at;

  @visibleForTesting
  List<YearPageData> get pages => _pages;

  @visibleForTesting
  void show(int page) => _go(page);

  @override
  void didChangeDependencies() {
    if (_recap == null) {
      final app = context.app;
      final recap = _recap = yearRecapOf(app);
      _collect();
      app.auth.book.addListener(_bookCame);
      if (app.session.value != null && app.auth.book.value.data == null) unawaited(app.auth.book.refresh());
      WidgetsBinding.instance.addPostFrameCallback((_) => keepYear(app, recap));
      _book = app.auth.book;
    }
    super.didChangeDependencies();
  }

  ValueNotifier<Object?>? _book;

  void _collect() {
    final app = context.app;
    final recap = _recap!;
    _grades = yearGrades(recap.year, book: app.auth.book.value.data, results: app.store.results.value);
    _pages = yearPages(recap, _grades, app.names);
  }

  void _bookCame() {
    if (!mounted || _at > 0) return;
    setState(() {
      _collect();
      _size = Size.zero;
    });
  }

  @override
  void dispose() {
    _book?.removeListener(_bookCame);
    _ticker.dispose();
    _beat.dispose();
    _pull.dispose();
    super.dispose();
  }

  @override
  void awakeChanged() {
    if (awake && !_ticker.isActive) {
      _before = Duration.zero;
      unawaited(_ticker.start());
    } else if (!awake) {
      _ticker.stop();
    }
  }

  void _tick(Duration now) {
    final dt = min(0.05, (now - _before).inMicroseconds / 1e6);
    _before = now;
    if (_held || _sets.isEmpty) return;
    _time += dt;
    for (final (i, set) in _sets.indexed) {
      if ((i - _camera).abs() <= 1) set.age += dt;
    }
    if (_cameraAge < _cameraSeconds) {
      _cameraAge = min(_cameraSeconds, _cameraAge + dt);
      _camera = _cameraFrom + (_at - _cameraFrom) * Curves.easeInOutCubic.transform(_cameraAge / _cameraSeconds);
    }
    _fox.advance(dt);
    if (_at < _pages.length - 1 && !MediaQuery.accessibleNavigationOf(context)) {
      _seen += dt / _pageSeconds;
      if (_seen >= 1) return _go(_at + 1);
    }
    _beat.hit();
  }

  void _go(int page) {
    if (page < 0 || page >= _pages.length || _sets.isEmpty) return;
    if (page == _at) {
      _seen = 0;
      _sets[page].age = 0;
      return _beat.hit();
    }
    final from = _at;
    setState(() {
      _at = page;
      _seen = 0;
    });
    final set = _sets[page];
    set
      ..age = 0
      ..struck = -1;
    if (!motion) {
      _camera = page.toDouble();
      _settle();
      return _beat.hit();
    }
    _cameraFrom = _camera;
    _cameraAge = 0;
    final width = _size.width;
    final side = page > from ? 1 : -1;
    final share = set.page.scene == YearScene.share;
    _fox.play([
      if (_fox.y > 0) FoxLeap(_fox.x + side * 74 * set.unit, 0),
      FoxGo(page * width + (share ? width + 200 * set.unit : set.start), run: true, within: 0.8),
      ...set.script(page * width),
    ]);
    _fox.rest = share ? FoxMode.sit : (set.rest.mode == FoxMode.wave ? FoxMode.sit : set.rest.mode);
  }

  void _settle() {
    if (_sets.isEmpty) return;
    final rest = _sets[_at].rest;
    _fox.place(_at * _size.width + rest.x, rest.y, rest.mode, right: rest.right);
  }

  void _lay(Size size, EdgeInsets inset, Pal pal) {
    if (size == _size && pal == _pal && _sets.length == _pages.length) return;
    final fresh = _size == Size.zero;
    _size = size;
    _pal = pal;
    final unit = min(size.width / 390, size.height / 800).clamp(0.6, 1.7);
    final ground = size.height - inset.bottom - 74 * unit;
    final room = (size.height - inset.top - 60) * 0.56;
    final ages = [for (final s in _sets) s.age];
    _sets = [
      for (final (i, p) in _pages.indexed)
        YearSet(page: p, tone: yearTone(i, pal.dark), size: size, ground: ground, room: min(room, ground - inset.top - 150), unit: unit, pal: pal)..age = i < ages.length ? ages[i] : 0,
    ];
    _fox.scale = _sets.first.foxScale;
    _camera = _at.toDouble();
    if (fresh && motion && _at == 0) {
      _fox.place(-70 * unit, 0, FoxMode.sit, right: true);
      _fox.play([FoxGo(_sets.first.start, run: true), ..._sets.first.script(0)]);
    } else {
      _settle();
    }
  }

  void _close() => unawaited(Navigator.of(context).maybePop());

  Future<void> _share() async {
    setState(() => _busy = true);
    final app = context.app;
    final dark = context.pal.dark;
    try {
      final bytes = await yearImage(_recap!, _grades, grades: _marks, outfit: _outfit, dark: dark);
      await app.sharing.files([(name: 'itogi-${_recap!.year}.png', mime: 'image/png', bytes: bytes)]);
    } catch (_) {
      if (mounted) showToast(context, 'Не удалось поделиться');
    }
    if (mounted) setState(() => _busy = false);
  }

  String get _outfit {
    final app = context.app;
    final season = context.pal.season;
    return app.store.season.value.outfitFor(season == Season.none ? Season.newYear : season);
  }

  void _dragged(DragEndDetails details) {
    final speed = details.primaryVelocity ?? 0;
    if (_pull.value > 110 || speed > 700) return _close();
    _pull.value = 0;
    _held = false;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final inset = MediaQuery.paddingOf(context);
    if (_recap!.empty) {
      return PageScaffold(title: 'Итоги ${_recap!.year}', children: const [EmptyBox(icon: 'result', title: 'Пока нечего показать')]);
    }
    return Scaffold(
      backgroundColor: c.background,
      body: ValueListenableBuilder<double>(
        valueListenable: _pull,
        builder: (context, pull, child) => pull == 0 ? child! : Transform.translate(offset: Offset(0, pull * 0.8), child: Transform.scale(scale: 1 - min(0.12, pull / 2600), child: ClipRRect(borderRadius: BorderRadius.circular(28), child: child))),
        child: LayoutBuilder(builder: (context, box) {
          _lay(box.biggest, inset, c);
          final last = _at == _pages.length - 1;
          final words = [for (var i = 0; i < _pages.length - 1; i++) (i - _at).abs() <= 2 || _cameraAge < _cameraSeconds ? _words(i, inset) : null];
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapUp: (d) {
              _held = false;
              _go(d.localPosition.dx < box.maxWidth * 0.32 ? _at - 1 : _at + 1);
            },
            onTapDown: (_) => _held = true,
            onTapCancel: () => _held = false,
            onLongPressStart: (_) => _held = true,
            onLongPressEnd: (_) => _held = false,
            onVerticalDragStart: (_) => _held = true,
            onVerticalDragUpdate: (d) => _pull.value = max(0, _pull.value + d.delta.dy),
            onVerticalDragEnd: _dragged,
            onVerticalDragCancel: () {
              _pull.value = 0;
              _held = false;
            },
            onHorizontalDragEnd: (d) {
              final speed = d.primaryVelocity ?? 0;
              if (speed.abs() > 200) _go(speed < 0 ? _at + 1 : _at - 1);
            },
            child: Stack(fit: StackFit.expand, children: [
              RepaintBoundary(child: CustomPaint(painter: _StoryPainter(this, _beat, _outfit, _sets))),
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _beat,
                  builder: (context, _) => Stack(children: [
                    for (var i = 0; i < _pages.length - 1; i++)
                      if ((i - _camera).abs() < 1) Positioned.fill(child: Transform.translate(offset: Offset((i - _camera) * box.maxWidth, 0), child: words[i])),
                  ]),
                ),
              ),
              if (last)
                Positioned.fill(
                  child: AnimatedBuilder(animation: _beat, builder: (context, child) => Transform.translate(offset: Offset((_at - _camera) * box.maxWidth, 0), child: child), child: _final(inset)),
                ),
              Positioned(left: 12, right: 12, top: inset.top + 8, child: _Bars(beat: _beat, count: _pages.length, at: () => _at, seen: () => motion ? _seen : 1, tone: _sets[_at].tone)),
              Positioned(
                left: 20,
                right: 4,
                top: inset.top + 14,
                child: Row(children: [
                  Expanded(child: Text('Итоги ${_recap!.year}', style: T.captionSemi.copyWith(color: _sets[_at].tone.ink), textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5))),
                  Tap(label: 'Закрыть', onTap: _close, child: SizedBox(width: 48, height: 48, child: Center(child: AppIcon('close', size: 22, color: _sets[_at].tone.ink)))),
                ]),
              ),
              if (MediaQuery.accessibleNavigationOf(context)) _spokenControls(inset),
            ]),
          );
        }),
      ),
    );
  }

  Widget _spokenControls(EdgeInsets inset) => Positioned(
        left: 0,
        right: 0,
        bottom: inset.bottom,
        child: Row(children: [
          if (_at > 0) Expanded(child: Semantics(button: true, label: 'Назад', onTap: () => _go(_at - 1), child: const SizedBox(height: 56))),
          if (_at < _pages.length - 1) Expanded(child: Semantics(button: true, label: 'Дальше', onTap: () => _go(_at + 1), child: const SizedBox(height: 56))),
        ]),
      );

  Widget _words(int index, EdgeInsets inset) {
    final set = _sets[index];
    final page = set.page;
    final unit = set.unit;
    final space = max(80.0, set.ground - set.room - inset.top - 62);
    return Semantics(
      container: true,
      liveRegion: index == _at,
      label: page.spoken,
      excludeSemantics: true,
      child: Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, inset.top + 62, 20, 0),
          child: SizedBox(
            height: space,
            width: double.infinity,
            child: Builder(builder: (context) {
              final width = _size.width - 40;
              final scale = _fit(set, width, space, MediaQuery.textScalerOf(context).scale(20) / 20);
              final title = _titleStyle(set, scale), body = _bodyStyle(set, scale);
              return MediaQuery.withNoTextScaling(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: width,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(page.title, style: title),
                      SizedBox(height: 10 * unit),
                      for (final (i, name) in page.names.indexed)
                        Padding(
                          padding: EdgeInsets.only(bottom: 6 * unit),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            SizedBox(width: 24 * unit * scale, child: Text('${i + 1}', style: body.copyWith(fontWeight: FontWeight.w600, color: set.tone.accent))),
                            Expanded(child: Text(name, style: body.copyWith(fontWeight: i == 0 ? FontWeight.w600 : FontWeight.w500))),
                          ]),
                        ),
                      for (final line in page.lines) Padding(padding: EdgeInsets.only(bottom: 6 * unit), child: Text(line, style: body)),
                    ]),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  TextStyle _titleStyle(YearSet set, double scale) => T.display.copyWith(fontSize: 38 * set.unit * scale, height: 1.1, letterSpacing: -0.6, color: set.tone.ink);

  TextStyle _bodyStyle(YearSet set, double scale) => T.heading.copyWith(fontSize: 19 * set.unit * scale, height: 1.3, fontWeight: FontWeight.w500, color: set.tone.ink);

  double _fit(YearSet set, double width, double space, double wanted) {
    final page = set.page;
    (double, double) measure(String text, TextStyle style, double limit) {
      final painter = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout(maxWidth: limit);
      final size = (painter.height, painter.minIntrinsicWidth);
      painter.dispose();
      return size;
    }

    for (var scale = wanted.clamp(0.8, 2.0); scale > 0.6; scale -= 0.08) {
      final unit = set.unit;
      final body = _bodyStyle(set, scale);
      final inner = width - 24 * unit * scale;
      final parts = [
        (measure(page.title, _titleStyle(set, scale), width), width),
        for (final name in page.names) (measure(name, body.copyWith(fontWeight: FontWeight.w600), inner), inner),
        for (final line in page.lines) (measure(line, body, width), width),
      ];
      final height = parts.fold(10 * unit + 6 * unit * (parts.length - 1), (sum, p) => sum + p.$1.$1);
      if (height <= space && parts.every((p) => p.$1.$2 <= p.$2)) return scale;
    }
    return 0.6;
  }

  Widget _final(EdgeInsets inset) {
    final c = context.pal;
    final tone = _sets.last.tone;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, inset.top + 66, 20, inset.bottom + 16),
      child: Column(children: [
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 9 / 16,
              child: Semantics(
                image: true,
                label: 'Картинка с итогами ${_recap!.year} года',
                child: RepaintBoundary(child: CustomPaint(painter: YearCardPainter(_recap!, _grades, grades: _marks, outfit: _outfit, dark: c.dark))),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_grades.average != null)
          Tap(
            label: 'Средний балл на картинке',
            onTap: () => setState(() => _marks = !_marks),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(children: [
                Expanded(child: Text('Средний балл на\u00A0картинке', maxLines: 2, style: T.subject.copyWith(color: tone.ink))),
                const SizedBox(width: 12),
                SwitchPill(value: _marks),
              ]),
            ),
          ),
        const SizedBox(height: 8),
        PrimaryButton(label: _busy ? 'Готовлю…' : 'Поделиться', enabled: !_busy, onTap: _share),
      ]),
    );
  }
}

class _Bars extends StatelessWidget {
  const _Bars({required this.beat, required this.count, required this.at, required this.seen, required this.tone});
  final Listenable beat;
  final int count;
  final int Function() at;
  final double Function() seen;
  final YearTone tone;

  @override
  Widget build(BuildContext context) => SizedBox(height: 4, child: RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: _BarsPainter(beat, count, at, seen, tone))));
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(Listenable beat, this.count, this.at, this.seen, this.tone) : super(repaint: beat);
  final int count;
  final int Function() at;
  final double Function() seen;
  final YearTone tone;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 4.0;
    final w = (size.width - gap * (count - 1)) / count;
    final idle = Paint()..color = Color.lerp(tone.back, tone.ink, 0.24)!;
    final full = Paint()..color = tone.ink;
    for (var i = 0; i < count; i++) {
      final left = i * (w + gap);
      const round = Radius.circular(2);
      canvas.drawRRect(RRect.fromLTRBR(left, 0, left + w, size.height, round), idle);
      final part = i < at() || at() == count - 1 ? 1.0 : (i == at() ? seen().clamp(0.0, 1.0) : 0.0);
      if (part > 0) canvas.drawRRect(RRect.fromLTRBR(left, 0, left + w * part, size.height, round), full);
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.tone != tone || old.count != count;
}

class _StoryPainter extends CustomPainter {
  _StoryPainter(this.story, Listenable beat, this.outfit, this.sets) : super(repaint: beat);
  final YearPageState story;
  final String outfit;
  final List<YearSet> sets;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final camera = story._camera;
    final low = camera.floor().clamp(0, sets.length - 1), high = camera.ceil().clamp(0, sets.length - 1);
    final first = sets[low];
    final tone = low == high ? first.tone : YearTone.lerp(first.tone, sets[high].tone, camera - low);
    paintYearBack(canvas, size, first.ground, first.unit, tone, camera, story._time, story._pal!.dark);
    final fox = story._fox;
    canvas.save();
    canvas.translate(-camera * size.width, 0);
    for (var i = low; i <= high; i++) {
      sets[i].paint(canvas, i * size.width, fox, still: !story.motion);
    }
    fox.paint(canvas, first.ground, outfit: outfit);
    if (fox.mode == FoxMode.sleep) paintDreams(canvas, Offset(fox.x + 10, first.ground - fox.y), fox.time, fox.scale, tone.accent);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StoryPainter old) => old.sets != sets || old.outfit != outfit;
}

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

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

const _pageSeconds = 7.0;
const _cameraSeconds = 1.2;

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
  double _cameraAge = 0;
  int _at = 0;
  int _left = 0;
  double _leftFrom = 0;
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
    _sets[_at].age += dt;
    if (_left != _at) _sets[_left].age += dt;
    if (_cameraAge < _cameraSeconds) {
      _cameraAge = min(_cameraSeconds, _cameraAge + dt);
      final before = _camera;
      _camera = _cameraFrom + (_at - _cameraFrom) * Curves.easeInOutCubic.transform(_cameraAge / _cameraSeconds);
      _fox.drift = (_camera - before).abs() * _size.width * yearNearShift;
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
    final shown = _shown(from);
    setState(() {
      _left = from;
      _leftFrom = shown;
      _at = page;
      _seen = 0;
    });
    final set = _sets[page]..age = 0;
    if (!motion) {
      _camera = page.toDouble();
      _cameraAge = _cameraSeconds;
      _left = page;
      _settle();
      return _beat.hit();
    }
    _cameraFrom = _camera;
    _cameraAge = 0;
    _fox.play([FoxTread(_cameraSeconds, right: page > from), ..._arrive(set)]);
    _fox.rest = set.foxMode;
  }

  List<FoxTask> _arrive(YearSet set) => [
        FoxGo(set.foxX, run: set.page.scene == YearScene.share),
        const FoxFace(true),
        if (set.greets) const FoxDo(FoxMode.wave, 2.6),
      ];

  bool get _roomy => MediaQuery.textScalerOf(context).scale(10) <= 11.5 && _size.height / _sets.first.unit > 760;

  double _shown(int page) {
    if (!motion) return page == _at ? 1 : 0;
    if (page == _at) return Curves.easeOut.transform(((_cameraAge - 0.42) / 0.5).clamp(0.0, 1.0));
    if (page == _left) return _leftFrom * (1 - (_cameraAge / 0.26).clamp(0.0, 1.0));
    return 0;
  }

  void _settle() {
    if (_sets.isEmpty) return;
    _fox.place(_sets[_at].foxX, 0, _sets[_at].foxMode, right: true);
  }

  void _lay(Size size, EdgeInsets inset, Pal pal) {
    if (size == _size && pal == _pal && _sets.length == _pages.length) return;
    final fresh = _size == Size.zero;
    _size = size;
    _pal = pal;
    final unit = min(size.width / 390, size.height / 800).clamp(0.6, 1.7);
    final ground = size.height - inset.bottom - 74 * unit;
    final ages = [for (final s in _sets) s.age];
    _sets = [for (final (i, p) in _pages.indexed) YearSet(page: p, size: size, ground: ground, unit: unit, pal: pal)..age = i < ages.length ? ages[i] : 0];
    _fox.scale = _sets.first.foxScale;
    _camera = _at.toDouble();
    if (fresh && motion && _at == 0) {
      _fox.place(-60 * unit, 0, FoxMode.sit, right: true);
      _fox.play(_arrive(_sets.first));
      _fox.rest = _sets.first.foxMode;
    } else {
      _settle();
    }
  }

  void _close() => unawaited(Navigator.of(context).maybePop());

  Future<void> _share() async {
    setState(() => _busy = true);
    final app = context.app;
    try {
      final bytes = await yearImage(_recap!, _grades, grades: _marks, outfit: _outfit);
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
    final own = context.pal;
    final inset = MediaQuery.paddingOf(context);
    final c = Pal.darkPal.copyWith(season: own.season, pet: own.pet, corner: own.corner);
    if (_recap!.empty) {
      return PageScaffold(title: 'Итоги ${_recap!.year}', children: const [EmptyBox(icon: 'result', title: 'Пока нечего показать')]);
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light),
      child: PalScope(pal: c, child: Scaffold(
      backgroundColor: const Color(0xFF0A1129),
      body: ValueListenableBuilder<double>(
        valueListenable: _pull,
        builder: (context, pull, child) => pull == 0 ? child! : Transform.translate(offset: Offset(0, pull * 0.8), child: Transform.scale(scale: 1 - min(0.12, pull / 2600), child: ClipRRect(borderRadius: BorderRadius.circular(28), child: child))),
        child: LayoutBuilder(builder: (context, box) {
          _lay(box.biggest, inset, c);
          final last = _at == _pages.length - 1;
          final words = {for (final i in {_left, _at}) if (i < _pages.length - 1) i: _words(i, inset)};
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
              RepaintBoundary(child: CustomPaint(isComplex: true, willChange: true, painter: _StoryPainter(this, _beat, _outfit, _sets))),
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _beat,
                  builder: (context, _) => Stack(children: [
                    for (final e in words.entries)
                      if (_shown(e.key) case final shown when shown > 0) Positioned.fill(child: Opacity(opacity: shown, child: Transform.translate(offset: Offset(0, e.key == _at ? 10 * (1 - shown) : 0), child: e.value))),
                  ]),
                ),
              ),
              if (last)
                Positioned.fill(
                  child: AnimatedBuilder(animation: _beat, builder: (context, child) => Opacity(opacity: _shown(_at), child: Transform.translate(offset: Offset(0, 14 * (1 - _shown(_at))), child: child)), child: _final(inset)),
                ),
              Positioned(left: 12, right: 12, top: inset.top + 8, child: _Bars(beat: _beat, count: _pages.length, at: () => _at, seen: () => motion ? _seen : 1)),
              Positioned(
                left: 20,
                right: 4,
                top: inset.top + 14,
                child: Row(children: [
                  Expanded(child: Text('Итоги ${_recap!.year}', style: T.captionSemi.copyWith(color: yearInk), textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5))),
                  Tap(label: 'Закрыть', onTap: _close, child: SizedBox(width: 48, height: 48, child: Center(child: AppIcon('close', size: 22, color: yearInk)))),
                ]),
              ),
              if (MediaQuery.accessibleNavigationOf(context)) _spokenControls(inset),
            ]),
          );
        }),
      ),
    )),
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
    final space = max(80.0, set.ground - set.stage - inset.top - 62);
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
              final top = page.bars.isEmpty ? 1 : page.bars.reduce(max);
              return MediaQuery.withNoTextScaling(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: width,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(page.title, style: title),
                      if (page.figure.isNotEmpty)
                        _Figure(key: ValueKey(index), text: page.figure, grows: page.counts, set: set, beat: _beat, still: !motion, style: _figureStyle(set, scale))
                      else
                        SizedBox(height: 10 * unit),
                      for (final (i, name) in page.names.indexed)
                        Padding(
                          padding: EdgeInsets.only(bottom: 14 * unit),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            SizedBox(width: 24 * unit * scale, child: Text('${i + 1}', style: body.copyWith(fontWeight: FontWeight.w600, color: yearAccent))),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(name, style: body.copyWith(fontWeight: i == 0 ? FontWeight.w600 : FontWeight.w500)),
                                SizedBox(height: 6 * unit),
                                FractionallySizedBox(widthFactor: page.bars[i] / top, child: Container(height: 4 * unit, decoration: BoxDecoration(color: i == 0 ? yearAccent : yearInk.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(2 * unit)))),
                              ]),
                            ),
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

  TextStyle _titleStyle(YearSet set, double scale) {
    final small = set.page.figure.isNotEmpty && set.page.scene != YearScene.wish && set.page.scene != YearScene.intro;
    return small ? T.heading.copyWith(fontSize: 22 * set.unit * scale, height: 1.25, color: yearInk) : T.display.copyWith(fontSize: 34 * set.unit * scale, height: 1.12, letterSpacing: -0.5, color: yearInk);
  }

  TextStyle _figureStyle(YearSet set, double scale) => T.display.copyWith(fontSize: 128 * set.unit * min(1.25, scale), height: 1.12, letterSpacing: -4, fontWeight: FontWeight.w600, color: yearAccent);

  TextStyle _bodyStyle(YearSet set, double scale) => T.heading.copyWith(fontSize: 18 * set.unit * scale, height: 1.32, fontWeight: FontWeight.w500, color: yearInk);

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
        if (page.figure.isNotEmpty) (measure(page.figure, _figureStyle(set, scale), width), width),
        for (final name in page.names) ((measure(name, body.copyWith(fontWeight: FontWeight.w600), inner).$1 + 18 * unit, measure(name, body.copyWith(fontWeight: FontWeight.w600), inner).$2), inner),
        for (final line in page.lines) (measure(line, body, width), width),
      ];
      final height = parts.fold(10 * unit + 6 * unit * (parts.length - 1), (sum, p) => sum + p.$1.$1);
      if (height <= space && parts.every((p) => p.$1.$2 <= p.$2)) return scale;
    }
    return 0.6;
  }

  Widget _final(EdgeInsets inset) {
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
                child: RepaintBoundary(child: CustomPaint(painter: YearCardPainter(_recap!, _grades, grades: _marks, outfit: _outfit))),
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
                Expanded(child: Text('Средний балл на\u00A0картинке', maxLines: 2, style: T.subject.copyWith(color: yearInk))),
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
  const _Bars({required this.beat, required this.count, required this.at, required this.seen});
  final Listenable beat;
  final int count;
  final int Function() at;
  final double Function() seen;

  @override
  Widget build(BuildContext context) => SizedBox(height: 3, child: RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: _BarsPainter(beat, count, at, seen))));
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(Listenable beat, this.count, this.at, this.seen) : super(repaint: beat);
  final int count;
  final int Function() at;
  final double Function() seen;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 4.0;
    final w = (size.width - gap * (count - 1)) / count;
    final idle = Paint()..color = yearInk.withValues(alpha: 0.26);
    final full = Paint()..color = yearInk;
    for (var i = 0; i < count; i++) {
      final left = i * (w + gap);
      const round = Radius.circular(2);
      canvas.drawRRect(RRect.fromLTRBR(left, 0, left + w, size.height, round), idle);
      final part = i < at() || at() == count - 1 ? 1.0 : (i == at() ? seen().clamp(0.0, 1.0) : 0.0);
      if (part > 0) canvas.drawRRect(RRect.fromLTRBR(left, 0, left + w * part, size.height, round), full);
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.count != count;
}

class _StoryPainter extends CustomPainter {
  _StoryPainter(this.story, Listenable beat, this.outfit, this.sets) : super(repaint: beat);
  final YearPageState story;
  final String outfit;
  final List<YearSet> sets;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final first = sets.first;
    final camera = story._camera;
    final at = sets.length < 2 ? 0.0 : camera / (sets.length - 1);
    final tone = yearTone(at);
    paintYearWorld(canvas, size, first.ground, first.unit, camera, at, story._time, moon: story._roomy);
    for (final i in {story._left, story._at}) {
      sets[i].paint(canvas, tone, story._shown(i), still: !story.motion);
    }
    final fox = story._fox;
    final hidden = story._shown(sets.length - 1);
    if (hidden >= 1) return;
    if (hidden > 0) canvas.saveLayer(Offset.zero & size, Paint()..color = Colors.black.withValues(alpha: 1 - hidden));
    paintYearFox(canvas, fox, first.ground, outfit);
    if (fox.mode == FoxMode.sleep) paintDreams(canvas, Offset(fox.x + 10, first.ground), fox.time, fox.scale, yearAccent);
    if (hidden > 0) canvas.restore();
  }

  @override
  bool shouldRepaint(_StoryPainter old) => old.sets != sets || old.outfit != outfit;
}

class _Figure extends StatefulWidget {
  const _Figure({super.key, required this.text, required this.grows, required this.set, required this.beat, required this.still, required this.style});
  final String text;
  final bool grows;
  final YearSet set;
  final Listenable beat;
  final bool still;
  final TextStyle style;

  @override
  State<_Figure> createState() => _FigureState();
}

class _FigureState extends State<_Figure> {
  late String _text = _now;

  String get _now {
    final whole = widget.grows && !widget.still ? int.tryParse(widget.text) : null;
    return whole == null ? widget.text : '${(whole * yearRise((widget.set.age - 0.45) / 1.1)).round()}';
  }

  void _tick() {
    final next = _now;
    if (next != _text) setState(() => _text = next);
  }

  @override
  void initState() {
    super.initState();
    widget.beat.addListener(_tick);
  }

  @override
  void didUpdateWidget(_Figure old) {
    super.didUpdateWidget(old);
    _text = _now;
  }

  @override
  void dispose() {
    widget.beat.removeListener(_tick);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(_text, maxLines: 1, softWrap: false, style: widget.style));
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/app_controller.dart';
import 'data/store.dart';
import 'data/widget_sync.dart';
import 'domain/season.dart';
import 'ui/appearance.dart';
import 'ui/derived.dart';
import 'ui/motion.dart';
import 'ui/first_run.dart';
import 'ui/routes.dart';
import 'ui/scope.dart';
import 'ui/shell.dart';
import 'ui/theme.dart';
import 'ui/type_settings.dart';

class App extends StatefulWidget {
  const App({super.key, required this.controller, this.scrollBehavior});
  final AppController controller;
  final ScrollBehavior? scrollBehavior;

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> with WidgetsBindingObserver {
  AppController get _c => widget.controller;
  late final WidgetSync _widgetSync = WidgetSync(_c, _c.native);

  final GlobalKey<NavigatorState> _navigator = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _c.tab.value = tabForStart(_c.store.prefs.value.startScreen);
    _c.startClock();
    _markVisit();
    unawaited(_c.start());
    _widgetSync.start();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_openPage()));
  }

  Future<void> _openPage() async {
    final page = await _c.native.takePage();
    final navigator = _navigator.currentState;
    if (!canLaunch(page) || navigator == null || !_c.store.prefs.value.onboarded) return;
    navigator.popUntil((route) => route.isFirst);
    unawaited(navigator.pushNamed('/$page'));
  }

  void _markVisit() {
    _c.store.visit(_c.clock.value.today);
    final now = _c.clock.now().millisecondsSinceEpoch;
    if (_c.store.focus.value?.over(now) ?? false) _c.store.stopFocus(now);
    _c.store.dropPastReminders(_c.clock.now().millisecondsSinceEpoch);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _widgetSync.stop();
    _c.stopClock();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _c.clock.tick();
      _markVisit();
      unawaited(_openPage());
      if (_c.store.prefs.value.autoSync) unawaited(_c.refreshAll(force: false));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Derived<(Prefs, Season)>(
      listenable: Listenable.merge([_c.store.prefs, _c.clock]),
      read: () => (_c.store.prefs.value, seasonOn(_c.clock.value.today)),
      builder: (context, state) {
        final (prefs, season) = state;
        final platformDark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
        final dark = switch (prefs.theme) {
          ThemeChoice.dark => true,
          ThemeChoice.light => false,
          ThemeChoice.system => platformDark,
        };
        final pal = resolvePal(dark ? Pal.darkPal : Pal.light, prefs, season: season);
        final motion = !MediaQuery.disableAnimationsOf(context);
        MotionPolicy.enabled = motion;
        Corners.scale = pal.corner;
        final bars = SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarBrightness: dark ? Brightness.dark : Brightness.light,
          statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
          systemStatusBarContrastEnforced: false,
          systemNavigationBarColor: pal.background,
          systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        );
        return AppScope(
          controller: _c,
          child: PalScope(
            pal: pal,
            child: MotionScope(
              enabled: motion,
              child: MaterialApp(
                title: 'Расписание пар',
                navigatorKey: _navigator,
                scrollBehavior: widget.scrollBehavior,
                debugShowCheckedModeBanner: false,
                theme: ThemeData(
                  useMaterial3: true,
                  brightness: dark ? Brightness.dark : Brightness.light,
                  fontFamily: TypeSettings.family,
                  scaffoldBackgroundColor: pal.background,
                  splashFactory: NoSplash.splashFactory,
                ),
                builder: (context, child) {
                  final mq = MediaQuery.of(context);
                  final scaler = prefs.largeText ? TextScaler.linear(mq.textScaler.scale(1) * 1.18) : mq.textScaler;
                  return AnnotatedRegion<SystemUiOverlayStyle>(value: bars, child: MediaQuery(data: mq.copyWith(textScaler: scaler), child: child!));
                },
                onGenerateRoute: (settings) => generateAppRoute(settings, _c),
                home: ValueListenableBuilder(
                  valueListenable: _c.model,
                  builder: (context, model, _) => prefs.onboarded && (model != null || prefs.activeTeacher.isNotEmpty) ? Shell(controller: _c) : FirstRunPage(controller: _c),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

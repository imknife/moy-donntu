import 'package:flutter/material.dart';

import 'motion.dart';

mixin Awake<W extends StatefulWidget> on State<W> {
  final _AwakeObserver _observer = _AwakeObserver();
  bool _resumed = true;
  bool _ticking = true;
  bool _front = true;
  bool _awake = false;
  bool motion = true;

  bool get awake => _awake;

  bool get wanted => true;

  void awakeChanged();

  @override
  void initState() {
    super.initState();
    _observer.onChange = (resumed) {
      _resumed = resumed;
      reviewAwake();
    };
    WidgetsBinding.instance.addObserver(_observer);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    motion = context.motionEnabled && !MediaQuery.disableAnimationsOf(context);
    _front = ModalRoute.isCurrentOf(context) ?? true;
    reviewAwake(ticking: TickerMode.valuesOf(context).enabled);
  }

  void reviewAwake({bool? ticking}) {
    _ticking = ticking ?? _ticking;
    final next = mounted && motion && _resumed && _ticking && _front && wanted;
    if (next == _awake) return;
    _awake = next;
    awakeChanged();
  }

  @override
  void dispose() {
    _awake = false;
    WidgetsBinding.instance.removeObserver(_observer);
    super.dispose();
  }
}

class _AwakeObserver with WidgetsBindingObserver {
  void Function(bool resumed)? onChange;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => onChange?.call(state == AppLifecycleState.resumed);
}

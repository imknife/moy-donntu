import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';

import 'app.dart';
import 'data/app_controller.dart';
import 'data/loader.dart';
import 'data/records.dart';
import 'data/store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const WebBoot());
}

Future<AppController> bootstrapWeb() async {
  final store = await AppStore.open();
  store.setPrefs((p) => p.copyWith(betaOn: true));
  final bytes = await readSeedBytes();
  final startup = await parseStartup(bytes, store.selection.value.group);
  return AppController(store: store, bytes: bytes, groups: startup.groups, loaded: startup.loaded, records: MemoryRecords());
}

class WebBoot extends StatelessWidget {
  const WebBoot({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppController>(
      future: bootstrapWeb(),
      builder: (context, snapshot) {
        final controller = snapshot.data;
        if (controller != null) return App(controller: controller, scrollBehavior: const _AnyPointerScroll());
        return const ColoredBox(color: Color(0xFF151E27), child: SizedBox.expand());
      },
    );
  }
}

class _AnyPointerScroll extends MaterialScrollBehavior {
  const _AnyPointerScroll();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();
}

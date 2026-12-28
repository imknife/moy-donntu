import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

class NativeStatus {
  const NativeStatus({
    this.notifications = true,
    this.exactAlarms = true,
    this.promoted = true,
    this.stoppedToday = false,
    this.manufacturer = '',
  });
  final bool notifications;
  final bool exactAlarms;
  final bool promoted;
  final bool stoppedToday;
  final String manufacturer;

  bool get vivo => manufacturer.contains('vivo') || manufacturer.contains('iqoo');

  factory NativeStatus.fromJson(Map<String, dynamic> j) => NativeStatus(
        notifications: j['notifications'] as bool? ?? true,
        exactAlarms: j['exactAlarms'] as bool? ?? true,
        promoted: j['promoted'] as bool? ?? true,
        stoppedToday: j['stoppedToday'] as bool? ?? false,
        manufacturer: j['manufacturer'] as String? ?? '',
      );
}

typedef SharedInput = ({String text, String name, Uint8List? bytes});

typedef ManualNote = ({int id, int at, String title, String body, String page});

abstract class NativeBridge {
  bool get available;
  Future<bool> sync(String snapshot);
  Future<void> resume();
  Future<NativeStatus> status();
  Future<void> requestNotifications();
  Future<bool> openSettings(String target);
  Future<bool> scheduleManual(int id, int at, String title, String body, {String page = ''});
  Future<void> cancelManual(int id);
  Future<bool> replaceManual(List<int> cancel, List<ManualNote> notes);
  Future<bool> watchAce(String data);
  Future<bool> openCalendarFile(String path);
  Future<int> buildNumber();
  Future<String> takePage();
  Future<SharedInput?> takeShared();
  Future<bool> setAlarm(int minute, String title);
  Future<String> installUpdate(String path, String sha256);
}

class MethodChannelBridge implements NativeBridge {
  static const _channel = MethodChannel('ru.donntu.schedule/native');

  @override
  bool get available => Platform.isAndroid;

  Future<T?> _call<T>(String method, [Object? arguments]) async {
    if (!available) return null;
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<bool> sync(String snapshot) async => await _call<bool>('sync', snapshot) ?? false;

  @override
  Future<void> resume() async => _call<bool>('resume');

  @override
  Future<NativeStatus> status() async {
    final raw = await _call<String>('status');
    if (raw == null) return const NativeStatus();
    return NativeStatus.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  @override
  Future<void> requestNotifications() async => _call<bool>('requestNotifications');

  @override
  Future<bool> openSettings(String target) async => await _call<bool>('openSettings', target) ?? false;

  @override
  Future<bool> scheduleManual(int id, int at, String title, String body, {String page = ''}) async => await _call<bool>('scheduleManual', {'id': id, 'at': at, 'title': title, 'body': body, 'page': page}) ?? false;

  @override
  Future<void> cancelManual(int id) async => _call<bool>('cancelManual', id);

  @override
  Future<bool> replaceManual(List<int> cancel, List<ManualNote> notes) async =>
      await _call<bool>('replaceManual', jsonEncode({'cancel': cancel, 'notes': [for (final n in notes) {'id': n.id, 'at': n.at, 'title': n.title, 'body': n.body, 'page': n.page}]})) ?? false;

  @override
  Future<bool> watchAce(String data) async => await _call<bool>('watchAce', data) ?? false;

  @override
  Future<bool> openCalendarFile(String path) async => await _call<bool>('openCalendar', path) ?? false;

  @override
  Future<String> takePage() async => await _call<String>('takePage') ?? '';

  @override
  Future<SharedInput?> takeShared() async {
    final raw = await _call<Map<Object?, Object?>>('takeShared');
    return raw == null ? null : (text: raw['text'] as String? ?? '', name: raw['name'] as String? ?? '', bytes: raw['bytes'] as Uint8List?);
  }

  @override
  Future<bool> setAlarm(int minute, String title) async => await _call<bool>('setAlarm', {'minute': minute, 'title': title}) ?? false;

  @override
  Future<int> buildNumber() async => (await _call<int>('buildNumber')) ?? 0;

  @override
  Future<String> installUpdate(String path, String sha256) async => await _call<String>('installUpdate', {'path': path, 'sha256': sha256}) ?? 'error';
}

class NoNativeBridge implements NativeBridge {
  const NoNativeBridge();

  @override
  bool get available => false;

  @override
  Future<bool> sync(String snapshot) async => false;

  @override
  Future<void> resume() async {}

  @override
  Future<NativeStatus> status() async => const NativeStatus();

  @override
  Future<void> requestNotifications() async {}

  @override
  Future<bool> openSettings(String target) async => false;

  @override
  Future<bool> scheduleManual(int id, int at, String title, String body, {String page = ''}) async => false;

  @override
  Future<void> cancelManual(int id) async {}

  @override
  Future<bool> replaceManual(List<int> cancel, List<ManualNote> notes) async => false;

  @override
  Future<bool> watchAce(String data) async => false;

  @override
  Future<bool> openCalendarFile(String path) async => false;

  @override
  Future<String> takePage() async => '';

  @override
  Future<SharedInput?> takeShared() async => null;

  @override
  Future<bool> setAlarm(int minute, String title) async => false;

  @override
  Future<int> buildNumber() async => 0;

  @override
  Future<String> installUpdate(String path, String sha256) async => 'error';
}

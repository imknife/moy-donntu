import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/backup.dart';
import '../data/native_bridge.dart';
import '../data/store.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'deadline_sheet.dart';
import 'icons.dart';
import 'scope.dart';
import 'settings_group.dart';
import 'theme.dart';
import 'type_settings.dart';
import 'update_ui.dart';

const appVersion = '1.0.0';

const _startNames = {'overview': 'Обзор', 'schedule': 'Расписание', 'services': 'Сервисы', 'profile': 'Профиль'};

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.app.store;
    return GroupedPage(
      title: 'Расписание',
      children: [
        ValueListenableBuilder2(
          first: store.selection,
          second: store.prefs,
          builder: (context, sel, prefs) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SettingsGroup(children: [
              SettingsRow(icon: 'schedule', title: 'Группа и подгруппа', detail: '${sel.group.isEmpty ? 'Не выбрана' : sel.group}${sel.subgroup > 0 ? ' · ${sel.subgroup} подгруппа' : ''}', onTap: () => context.open('groups')),
              SettingsRow(icon: 'start', title: 'Экран при запуске', detail: _startNames[prefs.startScreen] ?? 'Расписание', onTap: () => context.open('start-screen')),
            ]),
            SettingsGroup(title: 'Что показывать', top: 16, children: [
              SettingsToggle(title: 'Скрывать прошедшие пары', value: prefs.hidePast, onChanged: (v) => store.setPrefs((p) => p.copyWith(hidePast: v))),
              SettingsToggle(title: 'Показывать отменённые пары', value: prefs.showCancelled, onChanged: (v) => store.setPrefs((p) => p.copyWith(showCancelled: v))),
            ]),
          ]),
        ),
      ],
    );
  }
}

class ValueListenableBuilder2<A, B> extends StatelessWidget {
  const ValueListenableBuilder2({super.key, required this.first, required this.second, required this.builder});
  final ValueListenable<A> first;
  final ValueListenable<B> second;
  final Widget Function(BuildContext context, A a, B b) builder;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Listenable.merge([first, second]), builder: (context, _) => builder(context, first.value, second.value));
}

class StartScreenPage extends StatelessWidget {
  const StartScreenPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.app.store;
    final c = context.pal;
    return GroupedPage(
      title: 'Экран при запуске',
      children: [
        ValueListenableBuilder<Prefs>(
          valueListenable: store.prefs,
          builder: (context, prefs, _) => SettingsGroup(children: [
            for (final e in _startNames.entries)
              SettingsRow(
                icon: switch (e.key) { 'overview' => 'home', 'schedule' => 'schedule', 'services' => 'services', _ => 'profile' },
                title: e.value,
                trailing: prefs.startScreen == e.key ? AppIcon('check', size: 20, color: c.link) : const SizedBox(width: 0),
                onTap: () => store.setPrefs((p) => p.copyWith(startScreen: e.key)),
              ),
          ]),
        ),
      ],
    );
  }
}

class DataPage extends StatefulWidget {
  const DataPage({super.key});

  @override
  State<DataPage> createState() => _DataPageState();
}

class _DataPageState extends State<DataPage> {
  String _status = '';

  Future<void> _export() async {
    final app = context.app;
    final text = backupText(app.store.exportAll());
    try {
      await app.sharing.files([(name: 'donntu-${ymd(app.clock.value.today)}.json', mime: 'application/json', bytes: utf8.encode(text))]);
    } catch (_) {
      if (mounted) showToast(context, 'Не удалось сохранить копию');
    }
  }

  Future<void> _import() async {
    final app = context.app;
    final file = await FilePicker.pickFile();
    if (file == null || !mounted) return;
    final data = parseBackup(utf8.decode(await file.readAsBytes(), allowMalformed: true));
    if (!mounted) return;
    if (data == null) {
      showToast(context, 'Это не копия данных приложения');
      return;
    }
    if (!await confirm(context, title: 'Заменить данные на телефоне?', text: 'Заметки, дедлайны и настройки станут такими, как в файле.', ok: 'Заменить')) return;
    await app.restoreBackup(data);
    for (final d in app.store.deadlines.value) {
      await syncDeadlineReminder(app, d);
    }
    if (mounted) showToast(context, 'Данные восстановлены');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.pal;
    return GroupedPage(
      title: 'Данные',
      children: [
        ValueListenableBuilder<Prefs>(
          valueListenable: app.store.prefs,
          builder: (context, prefs, _) => SettingsGroup(children: [SettingsToggle(title: 'Обновлять автоматически', value: prefs.autoSync, onChanged: (v) => app.store.setPrefs((p) => p.copyWith(autoSync: v)))]),
        ),
        const VGap(groupGap),
        PrimaryButton(
          label: 'Обновить сейчас',
          onTap: () async {
            setState(() => _status = 'Обновляем…');
            final updated = await app.refreshAll();
            if (mounted) setState(() => _status = updated ? 'Данные обновлены' : 'Нет связи, показано сохранённое расписание');
          },
        ),
        SettingsGroup(title: 'Копия данных', top: 16, children: [
          SettingsRow(icon: 'share', title: 'Сохранить в файл', onTap: _export),
          SettingsRow(icon: 'file', title: 'Восстановить из файла', onTap: _import),
        ]),
        const VGap(groupGap),
        SettingsGroup(children: [
          SettingsRow(
            icon: 'privacy',
            title: 'Очистить временные данные',
            onTap: () async {
              await app.hub.records.removePrefix('public:');
              if (mounted) setState(() => _status = 'Временные данные очищены');
            },
          ),
        ]),
        if (_status.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_status, style: T.caption.copyWith(color: c.muted))),
      ],
    );
  }
}

const _reminderMinutes = [5, 10, 15, 30, 60];

class NotificationSettingsPage extends StatefulWidget {
  const NotificationSettingsPage({super.key});

  @override
  State<NotificationSettingsPage> createState() => _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<NotificationSettingsPage> with WidgetsBindingObserver {
  NativeStatus _status = const NativeStatus();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final status = await context.app.native.status();
    if (mounted) setState(() => _status = status);
  }

  Future<void> _permission({bool resume = false}) async {
    final app = context.app;
    if (resume) await app.native.resume();
    await app.native.requestNotifications();
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    if (!app.native.available) {
      return const GroupedPage(
        title: 'Напоминания',
        children: [EmptyBox(icon: 'bell', title: 'Только на Android', text: 'Напоминания, пара на экране блокировки и виджет работают на телефонах с Android.')],
      );
    }
    final s = _status;
    Widget problem(String title, String hint, String target, {VoidCallback? after}) => SettingsRow(
          icon: 'settings',
          title: title,
          detail: hint,
          onTap: () async {
            final opened = await app.native.openSettings(target);
            if (!opened && context.mounted) showToast(context, 'Откройте настройки приложения вручную');
            after?.call();
          },
        );
    return GroupedPage(
      title: 'Напоминания',
      children: [
        ValueListenableBuilder<Prefs>(
          valueListenable: app.store.prefs,
          builder: (context, prefs, _) {
            final problems = <Widget>[
              if (prefs.lockscreen || prefs.persistent || prefs.reminders || prefs.changeAlerts || prefs.examAlerts || prefs.ticketAlerts || prefs.markAlerts || prefs.evening) ...[
                if (!s.notifications) problem('Уведомления запрещены', 'Разрешить', 'notifications'),
              ],
              if (prefs.lockscreen || prefs.persistent || prefs.reminders) ...[
                if (!s.exactAlarms) problem('Нет точных будильников', 'Разрешить', 'exactAlarms'),
              ],
              if (prefs.lockscreen || prefs.persistent) ...[
                if (s.vivo && !prefs.autostartDone) problem('Автозапуск', 'Разрешить работу в фоне', 'autostart', after: () => app.store.setPrefs((p) => p.copyWith(autostartDone: true))),
              ],
              if (prefs.persistent && !s.promoted) problem('Нет закрепления на экране', 'Разрешить', 'promoted'),
            ];
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SettingsGroup(children: [
                SettingsToggle(
                  title: 'Напоминание перед парой',
                  value: prefs.reminders,
                  onChanged: (v) {
                    app.store.setPrefs((p) => p.copyWith(reminders: v));
                    if (v) _permission();
                  },
                ),
                if (prefs.reminders)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final m in _reminderMinutes) PillButton(label: '$m мин', selected: prefs.notificationMinutes == m, onTap: () => app.store.setPrefs((p) => p.copyWith(notificationMinutes: m))),
                    ]),
                  ),
                SettingsToggle(
                  title: 'Пара на экране блокировки',
                  value: prefs.lockscreen,
                  onChanged: (v) {
                    app.store.setPrefs((p) => p.copyWith(lockscreen: v));
                    if (v) _permission(resume: true);
                  },
                ),
                SettingsToggle(
                  title: 'Постоянное уведомление',
                  value: prefs.persistent,
                  onChanged: (v) {
                    app.store.setPrefs((p) => p.copyWith(persistent: v));
                    if (v) _permission(resume: true);
                  },
                ),
                SettingsToggle(
                  title: 'Изменения в расписании',
                  value: prefs.changeAlerts,
                  onChanged: (v) {
                    app.store.setPrefs((p) => p.copyWith(changeAlerts: v));
                    if (v) _permission();
                  },
                ),
                SettingsToggle(
                  title: 'Накануне зачёта и экзамена',
                  value: prefs.examAlerts,
                  onChanged: (v) {
                    app.store.setPrefs((p) => p.copyWith(examAlerts: v));
                    if (v) _permission();
                  },
                ),
                SettingsToggle(
                  title: 'Билет дня в 9:00',
                  value: prefs.ticketAlerts,
                  onChanged: (v) {
                    app.store.setPrefs((p) => p.copyWith(ticketAlerts: v));
                    if (v) _permission();
                  },
                ),
                if (app.session.value != null)
                  SettingsToggle(
                    title: 'Новые записи в зачётке',
                    value: prefs.gradeAlerts,
                    onChanged: (v) {
                      app.store.setPrefs((p) => p.copyWith(gradeAlerts: v));
                      if (v) _permission();
                    },
                  ),
                SettingsToggle(
                  title: 'Отметить пары после занятий',
                  value: prefs.markAlerts,
                  onChanged: (v) {
                    app.store.setPrefs((p) => p.copyWith(markAlerts: v));
                    if (v) _permission();
                  },
                ),
                SettingsToggle(
                  title: 'Вечером о завтрашних парах',
                  value: prefs.evening,
                  onChanged: (v) {
                    app.store.setPrefs((p) => p.copyWith(evening: v));
                    if (v) _permission();
                  },
                ),
              ]),
              const VGap(groupGap),
              SettingsGroup(children: [SettingsRow(icon: 'bell', title: 'Поставленные напоминания', onTap: () => context.open('reminders'))]),
              if (problems.isNotEmpty || (s.stoppedToday && (prefs.lockscreen || prefs.persistent))) ...[
                const VGap(groupGap),
                SettingsGroup(children: [
                  if (s.stoppedToday && (prefs.lockscreen || prefs.persistent))
                    SettingsRow(
                      icon: 'sync',
                      title: 'Остановлено на сегодня',
                      detail: 'Включить снова',
                      onTap: () async {
                        await app.native.resume();
                        await _load();
                      },
                    ),
                  ...problems,
                ]),
              ],
            ]);
          },
        ),
      ],
    );
  }
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  Future<String> _seedLine() async {
    try {
      final meta = jsonDecode(await rootBundle.loadString('assets/seed/seed-meta.json')) as Map<String, dynamic>;
      final d = toMsk(DateTime.parse(meta['dataUpdatedAt'] as String));
      String p(int n) => n.toString().padLeft(2, '0');
      final n = meta['groups'] as int;
      return 'Встроенное расписание от ${p(d.day)}.${p(d.month)} в ${d.hour}:${p(d.minute)} · $n ${plural(n, 'группа', 'группы', 'групп')}';
    } catch (_) {
      return '';
    }
  }

  String _loadedLine(BuildContext context) {
    final app = context.app;
    final pkg = app.model.value?.pkg;
    final t = pkg == null ? null : DateTime.tryParse(pkg.updatedAt);
    if (t == null) return '';
    final d = toMsk(t);
    String p(int n) => n.toString().padLeft(2, '0');
    final n = app.groups.value.length;
    return 'Расписание от ${d.day} ${monthsGenitive[d.month - 1]}, ${p(d.hour)}:${p(d.minute)} · $n ${plural(n, 'группа', 'группы', 'групп')}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final brand = context.app.brand.value;
    return GroupedPage(
      title: 'О приложении',
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: surfaceDecoration(c, groupRadius),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const IconTile('schedule', size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(brand.title, style: T.display.copyWith(color: c.text, fontSize: 24, height: 30 / 24)),
                Text(brand.disclaimer, style: T.caption.copyWith(color: c.muted)),
                ListenableBuilder(
                  listenable: context.app.updates,
                  builder: (context, _) {
                    final build = context.app.updates.current;
                    return Text('Версия $appVersion${build > 0 ? ' · сборка $build' : ''}'.cased, style: T.caption.copyWith(color: c.muted));
                  },
                ),
                ListenableBuilder(
                  listenable: Listenable.merge([context.app.model, context.app.groups]),
                  builder: (context, _) {
                    final loaded = _loadedLine(context);
                    if (loaded.isNotEmpty) return Text(loaded, style: T.caption.copyWith(color: c.muted));
                    return FutureBuilder<String>(
                      future: _seedLine(),
                      builder: (context, snap) => (snap.data ?? '').isEmpty ? const SizedBox.shrink() : Text(snap.data!, style: T.caption.copyWith(color: c.muted)),
                    );
                  },
                ),
              ]),
            ),
          ]),
        ),
        const UpdateSection(),
      ],
    );
  }
}

class LinksPage extends StatelessWidget {
  const LinksPage({super.key});

  static const _sections = [
    ('Университет', [
      ('Сайт ДонНТУ', 'donntu.ru', 'https://donntu.ru/', 'link'),
      ('Личный кабинет ACE', 'ace.donntu.ru', 'https://ace.donntu.ru', 'card'),
      ('Дистанционное обучение', 'donntu.ru/distance-learning', 'https://donntu.ru/distance-learning', 'lecture'),
      ('Научно-техническая библиотека', 'donntu.ru/library', 'https://donntu.ru/library', 'knowledge'),
    ]),
    ('Официальные каналы', [
      ('Telegram', 'ДонНТУ г. Донецк', 'https://t.me/donetsk_donntu', 'send'),
      ('MAX', 'ДонНТУ г. Донецк', 'https://max.ru/id9303013012_biz', 'feedback'),
      ('ВКонтакте', 'vk.com/donetsk.donntu', 'https://vk.com/donetsk.donntu', 'people'),
    ]),
    ('Общежитие', [
      ('Документы об оплате', 'donntu.ru/sveden/paid_edu', 'https://donntu.ru/sveden/paid_edu', 'wallet'),
      ('Дирекция студгородка', 'ул. Артёма, 131 · +7 (856) 301-03-63', 'tel:+78563010363', 'phone'),
      ('Общежитие № 5', 'ул. Челюскинцев, 186а · +7 (856) 338-48-11', 'tel:+78563384811', 'phone'),
      ('Общежитие № 8', 'пр. Б. Хмельницкого, 100 · +7 (856) 338-00-90', 'tel:+78563380090', 'phone'),
      ('Общежитие № 9', 'ул. Челюскинцев, 184а · +7 (856) 338-46-48', 'tel:+78563384648', 'phone'),
    ]),
    ('Telegram факультетов', [
      ('ФИСП', 'Интеллектуальные системы и программирование', 'https://t.me/ISPstudents', 'send'),
      ('ФИСТ', 'Информационные системы и технологии', 'https://t.me/ist_donntu', 'send'),
      ('ФКИТА', 'Компьютерные технологии и автоматика', 'https://t.me/fcita_donntu', 'send'),
      ('ФИЭР', 'Электроэнергетика и робототехника', 'https://t.me/fier_DonNTU_Donetsk', 'send'),
      ('ФИМП', 'Интегрированные и мехатронные производства', 'https://t.me/firstFIMP', 'send'),
      ('ФМТ', 'Металлургия и теплоэнергетика', 'https://t.me/fmt_donntu', 'send'),
      ('ФННЗ', 'Недропользование и науки о Земле', 'https://t.me/+0RqyLss2ZeRiYTEy', 'send'),
      ('ГФ', 'Горный факультет', 'https://t.me/+ToSqYAZJoPwyMTc6', 'send'),
      ('ИЭФ', 'Инженерно-экономический факультет', 'https://t.me/ief_donntu', 'send'),
      ('Библиотека', 'Новости НТБ', 'https://t.me/BIBLDONNTU', 'send'),
    ]),
    ('Поступление', [
      ('Поступающим', 'Правила приёма и экзамены', 'https://donntu.ru/portal-abiturientov', 'result'),
      ('Контакты факультетов', 'Телефоны и почта для поступления', 'https://donntu.ru/kontakty-fakultetov-dlya-postupleniya', 'people'),
      ('Приёмная комиссия', '+7 (949) 352-85-18', 'tel:+79493528518', 'phone'),
    ]),
  ];

  @override
  Widget build(BuildContext context) {
    return GroupedPage(
      title: 'Полезные ссылки',
      children: [
        for (final (title, links) in _sections)
          SettingsGroup(title: title, top: 12, children: [
            for (final (name, detail, url, icon) in links) SettingsRow(icon: icon, title: name, detail: detail, trailing: const SizedBox(width: 0), onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)),
          ]),
      ],
    );
  }
}

class FeedbackPage extends StatefulWidget {
  const FeedbackPage({super.key, this.date, this.group, this.subject, this.num});
  final String? date;
  final String? group;
  final String? subject;
  final int? num;

  @override
  State<FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends State<FeedbackPage> {
  final TextEditingController _text = TextEditingController();
  String _status = '';
  Object? _error;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final app = context.app;
    final group = widget.group ?? app.store.selection.value.group;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await app.hub.api.send('/reports', body: {
        'groupCode': group,
        if (widget.date != null) 'date': widget.date,
        if (widget.num != null && widget.num != 0) 'num': widget.num,
        if (widget.subject != null) 'subject': widget.subject,
        'text': _text.text.trim(),
      });
      if (mounted) {
        setState(() {
          _status = 'Сообщение принято сервером';
          _text.clear();
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final app = context.app;
    final group = widget.group ?? app.store.selection.value.group;
    return GroupedPage(
      title: 'Сообщить об ошибке',
      children: [
        Text('$group · ${widget.subject ?? 'Расписание'}', style: T.body.copyWith(color: c.muted)),
        const VGap(8),
        TextField(
          controller: _text,
          minLines: 4,
          maxLines: null,
          onChanged: (_) => setState(() {}),
          style: T.body.copyWith(color: c.text),
          cursorColor: c.link,
          decoration: InputDecoration(
            hintText: 'Опишите ошибку или изменение',
            hintStyle: T.body.copyWith(color: c.muted),
            filled: true,
            fillColor: c.island,
            contentPadding: const EdgeInsets.all(14),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          ),
        ),
        const VGap(8),
        PrimaryButton(label: 'Отправить диспетчеру', enabled: _text.text.trim().isNotEmpty && group.isNotEmpty && !_busy && app.hub.api.enabled, onTap: _send),
        if (!app.hub.api.enabled) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Отправка работает, когда настроен адрес сервера.'.cased, style: T.caption.copyWith(color: c.muted))),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: ErrorBox(error: _error!)),
        if (_status.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_status, style: T.captionSemi.copyWith(color: c.link))),
      ],
    );
  }
}

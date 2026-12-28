import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/admission.dart';
import '../domain/payments.dart';
import '../domain/quotas.dart';
import '../domain/schedule_share.dart';
import '../domain/study_tools.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'derived.dart';
import 'flow_page.dart';
import 'icons.dart';
import 'pay_page.dart';
import 'plan_page.dart' show PlanFact;
import 'quota_page.dart' show quotaLine;
import 'scope.dart';
import 'settings_group.dart';
import 'sheet.dart';
import 'theme.dart';
import 'widgets.dart';

String money(int value) {
  final digits = '$value';
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write('\u00a0');
    out.write(digits[i]);
  }
  return '$out\u00a0₽';
}

String placesText(int places) => places == 0 ? 'только платно' : '$places ${plural(places, 'бюджетное место', 'бюджетных места', 'бюджетных мест')}';

String _when(AdmissionEvent e) => formatDayDate(parseYmd(e.date)!);

class AdmissionPage extends StatelessWidget {
  const AdmissionPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ListenableBuilder(
      listenable: Listenable.merge([app.store.applicant, app.clock]),
      builder: (context, _) {
        final who = app.store.applicant.value;
        final today = app.clock.value.today;
        final coming = [
          for (final e in openDays) (e, 'День открытых дверей'),
          for (final e in olympiads) (e, 'Олимпиада'),
        ].where((x) => !parseYmd(x.$1.date)!.isBefore(today)).toList()
          ..sort((a, b) => a.$1.date.compareTo(b.$1.date));
        final fits = directions.where((d) => d.fits(who)).length;
        final chosen = who.chosen;
        void mark(String key) {
          HapticFeedback.selectionClick();
          app.store.setApplicant(who.toggleDone(key));
        }

        return FlowPage(title: 'Поступающим', detail: 'Сроки приёма $admissionYear года, новых пока нет', children: [
          if (coming.firstOrNull case final next?)
            NextStrip(
              label: _left(parseYmd(next.$1.date)!, today),
              title: next.$2,
              value: '${_when(next.$1)} · ${next.$1.title}',
              onTap: () => context.open('admission-events'),
            ),
          const FlowHead('Шаги'),
          FlowSteps(steps: [
            FlowStep(
              title: 'Выбрать направление',
              detail: chosen.isNotEmpty ? [for (final d in chosen) '${d.name}, ${d.faculty}'].join('\n') : (fits > 0 ? 'Подходит $fits из ${directions.length}' : '${directions.length} ${plural(directions.length, 'направление', 'направления', 'направлений')}'),
              done: chosen.isNotEmpty,
              onTap: () => context.open('directions'),
            ),
            FlowStep(
              title: 'Собрать документы',
              detail: '${who.documents.length} из ${admissionDocuments.length}',
              progress: who.documents.length / admissionDocuments.length,
              done: who.documents.length >= admissionDocuments.length || who.done.contains('papers'),
              onTap: () => context.open('apply'),
              onMark: () => mark('papers'),
            ),
            FlowStep(title: 'Подать заявление', detail: budgetSteps[0].when, done: who.done.contains('sent'), onTap: () => context.open('apply'), onMark: () => mark('sent')),
            FlowStep(title: 'Подать согласие на зачисление', detail: budgetSteps[5].when, done: who.done.contains('agreed'), onTap: () => context.open('apply'), onMark: () => mark('agreed')),
            FlowStep(title: 'Дождаться приказа', detail: budgetSteps[6].when, done: who.done.contains('enrolled'), onTap: () => openLink(context, 'https://donntu.ru/portal-abiturientov'), onMark: () => mark('enrolled')),
            FlowStep(title: 'Первая неделя', done: _weekDone(who) == weekKeys.length, detail: '${_weekDone(who)} из ${weekKeys.length}', onTap: () => context.open('first-week')),
          ]),
          const FlowRule(),
          FlowLine(icon: 'star', title: 'Дополнительные баллы', detail: 'До 10 за достижения', onTap: () => _showAchievements(context)),
          FlowLine(icon: 'academic', title: 'События', detail: 'Дни открытых дверей и олимпиады', onTap: () => context.open('admission-events')),
          FlowLine(icon: 'people', title: 'Льготы и квоты', detail: who.rights.isEmpty ? 'Кому положены и какие документы' : [for (final r in QuotaPlan(who.rights).rights) rightNames[r]!].join(', '), onTap: () => context.open('quotas')),
          FlowLine(icon: 'bed', title: 'Общежитие', detail: 'Цена, заселение, правила', onTap: () => context.open('dorms')),
          FlowLine(icon: 'wallet', title: 'Стипендии', detail: 'От 3 500 ₽ в месяц', onTap: () => context.open('stipend')),
          FlowLine(icon: 'phone', title: 'Контакты', detail: 'Приёмная комиссия и факультеты', onTap: () => context.open('admission-contacts')),
          FlowLine(icon: 'people', title: 'Родителям', detail: 'Учёба, оплата, телефоны', onTap: () => context.open('parents')),
        ]);
      },
    );
  }
}

String _left(DateTime date, DateTime today) {
  final days = date.difference(today).inDays;
  return days == 0 ? 'Сегодня' : (days == 1 ? 'Завтра' : 'Через $days ${plural(days, 'день', 'дня', 'дней')}');
}

const weekKeys = ['w-group', 'w-channel', 'w-dorm', 'w-bells', 'w-ace', 'w-library'];

int _weekDone(Applicant who) => weekKeys.where(who.done.contains).length;

Future<void> _showAchievements(BuildContext context) => showAppSheet<void>(
      context,
      title: 'Дополнительные баллы',
      subtitle: 'Правила $admissionYear года, в сумме не больше 10',
      builder: (ctx) {
        final c = ctx.pal;
        return Column(children: [
          SheetGroup(children: [
            for (final (title, points) in achievements)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [
                  Expanded(child: Text(title, style: T.subject.copyWith(color: c.text))),
                  const SizedBox(width: 12),
                  Text(points, style: T.heading.copyWith(color: c.link)),
                ]),
              ),
          ]),
          const VGap(12),
          SheetButton(label: 'Полный список в правилах', onTap: () => openLink(ctx, 'https://donntu.ru/portal-abiturientov/pravila-priema-na-20262027-uchebnyy-god')),
        ]);
      },
    );

class DirectionsPage extends StatefulWidget {
  const DirectionsPage({super.key});

  @override
  State<DirectionsPage> createState() => _DirectionsPageState();
}

class _DirectionsPageState extends State<DirectionsPage> {
  bool _all = false;
  String _faculty = '';

  Future<void> _pickFaculty() async {
    final keys = ['', ...facultyNames.keys];
    final picked = await showChoiceSheet(context, title: 'Факультет', options: [for (final k in keys) k.isEmpty ? 'Все факультеты' : k], details: [for (final k in keys) facultyNames[k] ?? ''], selected: keys.indexOf(_faculty));
    if (picked != null && mounted) setState(() => _faculty = keys[picked]);
  }

  Future<void> _pickBonus(Applicant who) async {
    final picked = await showChoiceSheet(context, title: 'Дополнительные баллы', options: [for (var i = 0; i <= 10; i++) i == 0 ? 'Нет' : '$i'], selected: who.bonus);
    if (picked != null && mounted) context.app.store.setApplicant(who.copyWith(bonus: picked));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ValueListenableBuilder<Applicant>(
      valueListenable: app.store.applicant,
      builder: (context, who, _) {
        final c = context.pal;
        final chosen = who.scores.isNotEmpty;
        final pool = [for (final d in directions) if (_faculty.isEmpty || d.faculty == _faculty) d];
        final fit = [for (final d in pool) if (d.fits(who)) d];
        final shown = _all || !chosen ? pool : fit;
        final asked = examSubjects.keys.where(who.scores.containsKey).toList();
        return GroupedPage(title: 'Направления', children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
            child: Text('Какие экзамены сдаёте', style: T.heading.copyWith(color: c.text)),
          ),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in examSubjects.entries)
              SheetChip(
                label: e.value.$1,
                selected: who.scores.containsKey(e.key),
                onTap: () {
                  HapticFeedback.selectionClick();
                  app.store.setApplicant(who.toggle(e.key));
                },
              ),
          ]),
          if (chosen)
            SettingsGroup(title: 'Баллы', top: 16, children: [
              for (final key in asked) _ScoreRow(key: ValueKey(key), subject: key, value: who.scores[key]!, onChanged: (v) => app.store.setApplicant(app.store.applicant.value.withScore(key, v))),
              SettingsRow(
                title: 'Дополнительные баллы',
                trailing: Text(who.bonus == 0 ? 'Нет' : '${who.bonus}', style: T.subject.copyWith(color: c.link)),
                onTap: () => _pickBonus(who),
              ),
            ]),
          const VGap(20),
          Row(children: [
            if (chosen) Expanded(child: SegmentedPill(options: ['Подходят ${fit.length}', 'Все ${pool.length}'], value: _all ? 1 : 0, height: 44, onChanged: (v) => setState(() => _all = v == 1))),
            if (chosen) const SizedBox(width: 8),
            SelectorPill(label: 'Факультет', value: _faculty.isEmpty ? (chosen ? 'Все' : 'Все факультеты') : _faculty, onTap: _pickFaculty),
          ]),
          const VGap(4),
          if (shown.isEmpty)
            const Padding(padding: EdgeInsets.only(top: 8), child: EmptyBox(icon: 'search', title: 'Подходящих направлений нет', text: 'Обычно нужны русский язык, математика и ещё один предмет'))
          else
            SettingsGroup(children: [for (final d in shown) _DirectionRow(direction: d, score: d.score(who) ?? 0, picked: who.picked.contains(d.id))]),
          Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: Text('Данные приёма $admissionYear года', style: T.micro.copyWith(color: c.muted))),
        ]);
      },
    );
  }
}

class _ScoreRow extends StatefulWidget {
  const _ScoreRow({super.key, required this.subject, required this.value, required this.onChanged});
  final String subject;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  State<_ScoreRow> createState() => _ScoreRowState();
}

class _ScoreRowState extends State<_ScoreRow> {
  late final _text = TextEditingController(text: widget.value == 0 ? '' : '${widget.value}');

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final (name, least) = examSubjects[widget.subject]!;
    final low = widget.value > 0 && widget.value < least;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: T.subject.copyWith(color: c.text)),
            Text('Минимум $least', style: T.caption.copyWith(color: low ? c.danger : c.muted)),
          ]),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: scaled(context, 72),
          child: Semantics(
            label: 'Балл: $name',
            child: TextField(
              controller: _text,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
              onChanged: (v) => widget.onChanged(int.tryParse(v) ?? 0),
              style: T.heading.copyWith(color: low ? c.danger : c.text),
              cursorColor: c.link,
              decoration: InputDecoration(
                hintText: 'балл',
                hintStyle: T.body.copyWith(color: c.muted),
                filled: true,
                fillColor: c.background,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 11),
                border: OutlineInputBorder(borderRadius: rounded(10), borderSide: BorderSide.none),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _DirectionRow extends StatelessWidget {
  const _DirectionRow({required this.direction, required this.score, required this.picked});
  final bool picked;
  final Direction direction;
  final int score;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final d = direction;
    return Tap(
      label: '${d.name}, ${d.faculty}',
      onTap: () => showDirection(context, d),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(children: [
          if (picked) ...[
            Semantics(label: 'Выбрано', child: Container(width: 24, height: 24, alignment: Alignment.center, decoration: BoxDecoration(color: c.link, shape: BoxShape.circle), child: AppIcon('check', size: 16, color: c.onLink))),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.name, style: T.subject.copyWith(color: c.text)),
              const VGap(2),
              Text('${d.faculty} · ${placesText(d.places)}', style: T.caption.copyWith(color: c.muted)),
            ]),
          ),
          if (score > 0) ...[const SizedBox(width: 12), Text('$score', style: T.heading.copyWith(color: c.link))],
          const SizedBox(width: 8),
          AppIcon('chevron', size: 16, color: c.muted),
        ]),
      ),
    );
  }
}

Future<void> showDirection(BuildContext context, Direction d) {
  final contact = facultyContacts[d.faculty]!;
  String exam(String key) => '${examSubjects[key]!.$1} — от ${examSubjects[key]!.$2}';
  final store = context.app.store;
  return showAppSheet<void>(
    context,
    title: d.name,
    subtitle: '${d.code} · ${d.specialist ? 'специалитет' : 'бакалавриат'}',
    builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ValueListenableBuilder<Applicant>(
        valueListenable: store.applicant,
        builder: (ctx, who, _) {
          final on = who.picked.contains(d.id);
          final full = !on && who.picked.length >= pickLimit;
          return PrimaryButton(
            label: on ? 'Убрать из моих' : (full ? 'Уже выбрано $pickLimit' : 'Выбрать направление'),
            enabled: !full,
            secondary: on,
            onTap: () {
              HapticFeedback.selectionClick();
              store.setApplicant(who.togglePick(d.id));
            },
          );
        },
      ),
      const VGap(8),
      SheetGroup(children: [
        PlanFact('Факультет', facultyNames[d.faculty]!),
        PlanFact('Бюджет', d.places == 0 ? 'Мест нет' : ['${d.places} ${plural(d.places, 'место', 'места', 'мест')}', if (quotaPlaces[d.id] case final p?) quotaLine(p)].join('\n')),
        PlanFact('Платно, за год', d.remote == 0 ? money(d.price) : '${money(d.price)}, заочно ${money(d.remote)}'),
        if (d.medical) const PlanFact('Медицинская справка', 'Обязательна'),
      ]),
      SheetGroup(label: 'Экзамены', children: [
        PlanFact('Обязательные', '${exam('r')}\n${exam(d.main)}'),
        PlanFact('Один на выбор', d.choice.split('').map(exam).join('\n')),
      ]),
      SheetGroup(label: d.profiles.length == 1 ? 'Профиль' : 'Профили', children: [
        for (final p in d.profiles) Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), child: Text(p, style: T.subject.copyWith(color: ctx.pal.text))),
      ]),
      SheetGroup(label: 'Связаться с факультетом', children: [
        ContactRow(icon: 'phone', title: contact.phones.first, url: phoneLink(contact.phones.first)),
        ContactRow(icon: 'mail', title: contact.mail, url: 'mailto:${contact.mail}'),
      ]),
    ]),
  );
}

class ApplyPage extends StatefulWidget {
  const ApplyPage({super.key});

  @override
  State<ApplyPage> createState() => _ApplyPageState();
}

class _ApplyPageState extends State<ApplyPage> {
  bool _paid = false;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ValueListenableBuilder<Applicant>(
      valueListenable: app.store.applicant,
      builder: (context, who, _) {
        return FlowPage(title: 'Документы и сроки', children: [
          FlowHead('Документы', value: '${who.documents.length} из ${admissionDocuments.length}'),
          for (final (i, title) in admissionDocuments.indexed)
            FlowCheck(
              title: title,
              done: who.documents.contains(i),
              onTap: () {
                HapticFeedback.selectionClick();
                app.store.setApplicant(who.toggleDocument(i));
              },
            ),
          FlowLine(icon: 'people', title: 'Документы по льготам', onTap: () => context.open('quotas')),
          const FlowRule(),
          const FlowHead('Как подать'),
          FlowLine(icon: 'link', title: 'Через Госуслуги', detail: 'Сервис «Поступление в вуз онлайн»', onTap: () => openLink(context, 'https://www.gosuslugi.ru/vuzonline')),
          FlowLine(icon: 'pin', title: 'Лично', detail: officePlace, onTap: () => openLink(context, _officeMap)),
          const FlowLine(icon: 'checklist', title: 'Не больше пяти направлений', detail: 'И не больше пяти вузов'),
          const FlowRule(),
          const FlowHead('Сроки', value: '$admissionYear год'),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: SegmentedPill(options: const ['Бюджет', 'Платно'], value: _paid ? 1 : 0, height: 40, onChanged: (v) => setState(() => _paid = v == 1)),
          ),
          for (final s in _paid ? paidSteps : budgetSteps) FlowFact(s.title, s.when),
          const FlowRule(),
          FlowLine(icon: 'file', title: 'Памятка абитуриенту', onTap: () => openLink(context, 'https://donntu.ru/sites/default/files/pk2026/pamyatka_abiturientu_2026.pdf')),
          FlowLine(icon: 'link', title: 'Портал абитуриента', onTap: () => openLink(context, 'https://donntu.ru/portal-abiturientov')),
        ]);
      },
    );
  }
}

final _officeMap = 'https://yandex.ru/maps/?text=${Uri.encodeComponent('Донецк, улица Артёма, 58')}';

Future<void> _toCalendar(BuildContext context, DateTime today) async {
  final events = <CalendarEvent>[
    for (final (kind, list, start) in [('День открытых дверей', openDays, 11 * 60), ('Олимпиада', olympiads, null)])
      for (final e in list)
        if (!parseYmd(e.date)!.isBefore(today)) (date: e.date, title: 'ДонНТУ, ${kind.toLowerCase()}: ${e.title}', detail: e.detail, start: start),
  ];
  final text = icsEvents(name: 'Поступление в ДонНТУ', events: events, now: DateTime.now());
  try {
    await context.app.sharing.files([(name: 'postuplenie.ics', mime: 'text/calendar', bytes: utf8.encode(text))]);
  } catch (_) {
    if (context.mounted) showToast(context, 'Не удалось открыть');
  }
}

class AdmissionEventsPage extends StatelessWidget {
  const AdmissionEventsPage({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: context.app.clock,
        builder: (context, now, _) {
          List<Widget> group(String title, List<AdmissionEvent> events) {
            final left = [for (final e in events) if (!parseYmd(e.date)!.isBefore(now.today)) e];
            return [
              if (left.isNotEmpty) FlowHead(title),
              for (final e in left) FlowLine(lead: DayLead(parseYmd(e.date)!), title: e.title, detail: e.detail),
            ];
          }

          return FlowPage(title: 'События', children: [
            ...group('Дни открытых дверей', openDays),
            const FlowRule(),
            ...group('Олимпиады', olympiads),
            FlowLine(icon: 'pencil', title: 'Записаться на олимпиаду', onTap: () => openLink(context, 'https://donntu.ru/portal-abiturientov/registr-na-olimp-v-2027-g')),
            FlowLine(icon: 'schedule', title: 'Добавить всё в календарь телефона', chevron: false, onTap: () => _toCalendar(context, now.today)),
            const FlowRule(),
            FlowLine(icon: 'lecture', title: 'Курсы подготовки', detail: 'ул. Артёма, 50, аудитория 9.100\n+7 (949) 467-90-58', onTap: () => openLink(context, 'tel:+79494679058')),
          ]);
        },
      );
}

class AdmissionContactsPage extends StatelessWidget {
  const AdmissionContactsPage({super.key});

  @override
  Widget build(BuildContext context) {
    Widget phone(String p) => FlowLine(icon: 'phone', title: p, chevron: false, onTap: () => openLink(context, phoneLink(p)));
    Widget mail(String m) => FlowLine(icon: 'mail', title: m, chevron: false, onTap: () => openLink(context, 'mailto:$m'));
    return FlowPage(title: 'Контакты', children: [
      const FlowHead('Приёмная комиссия'),
      FlowLine(icon: 'pin', title: officePlace, chevron: false, onTap: () => openLink(context, _officeMap)),
      for (final p in officePhones) phone(p),
      mail(officeMail),
      FlowLine(icon: 'phone', title: '8 (800) 301-44-55', detail: 'Контакт-центр Минобрнауки «Приём в вуз»', chevron: false, onTap: () => openLink(context, 'tel:88003014455')),
      for (final e in facultyContacts.entries) ...[
        const FlowRule(),
        FlowHead(e.key),
        for (final p in e.value.phones) phone(p),
        mail(e.value.mail),
      ],
    ]);
  }
}

class FirstWeekPage extends StatelessWidget {
  const FirstWeekPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ValueListenableBuilder<Applicant>(
      valueListenable: app.store.applicant,
      builder: (context, who, _) {
        FlowStep step(String key, String title, String detail, VoidCallback open) => FlowStep(
              title: title,
              detail: detail,
              done: who.done.contains(key),
              onTap: open,
              onMark: () {
                HapticFeedback.selectionClick();
                app.store.setApplicant(who.toggleDone(key));
              },
            );
        return FlowPage(title: 'Первая неделя', detail: '${_weekDone(who)} из ${weekKeys.length}', children: [
          FlowSteps(steps: [
            step(weekKeys[0], 'Найти свою группу', 'И выбрать её в приложении', () => context.open('groups')),
            step(weekKeys[1], 'Вступить в канал факультета', 'Там пишут объявления', () => context.open('links')),
            step(weekKeys[2], 'Заселиться в общежитие', 'Шаги, правила и цена', () => context.open('dorms')),
            step(weekKeys[3], 'Посмотреть звонки', '', () => context.open('bells')),
            step(weekKeys[4], 'Войти в кабинет ACE', 'Зачётка и студенческий билет', () => context.open('login')),
            step(weekKeys[5], 'Записаться в библиотеку', 'donntu.ru/library', () => openLink(context, 'https://donntu.ru/library')),
          ]),
          const FlowRule(),
          FlowLine(icon: 'campus', title: 'Карта корпусов', onTap: () => context.open('campus')),
          FlowLine(icon: 'lecture', title: 'Предметы и экзамены', onTap: () => context.open('plan')),
          FlowLine(icon: 'academic', title: 'Праздники, сессия и каникулы', onTap: () => context.open('academic')),
        ]);
      },
    );
  }
}

class ParentsPage extends StatelessWidget {
  const ParentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ListenableBuilder(
      listenable: Listenable.merge([app.model, app.clock, app.store.selection]),
      builder: (context, _) {
        final group = app.store.selection.value.group;
        final today = app.clock.value.today;
        final period = group.isEmpty ? null : currentPeriod(app.model.value?.pkg.calendar, today);
        final chosen = group.isNotEmpty;
        return FlowPage(title: 'Родителям', detail: chosen ? 'Группа $group' : '', children: [
          if (period != null)
            NextStrip(label: 'Сейчас', title: periodName[period.kind] ?? '', value: 'До ${formatDayDate(parseYmd(period.to)!)}', onTap: () => context.open('academic'))
          else if (!chosen)
            NextStrip(label: 'Начните отсюда', title: 'Выбрать группу студента', value: 'Откроются расписание, сессия и каникулы', onTap: () => context.open('groups')),
          const FlowHead('Оплата'),
          FlowLine(icon: 'bed', title: 'Общежитие', detail: 'QR-код и реквизиты', onTap: () => context.open('pay', {if (app.store.applicant.value.dorm > 0) 'dorm': '${app.store.applicant.value.dorm}'})),
          FlowLine(icon: 'wallet', title: 'Обучение', detail: 'QR-код, реквизиты, рассрочка', onTap: () => context.open('pay', {'for': 'study'})),
          FlowLine(icon: 'chart', title: 'Бюджет месяца', detail: 'Доходы и расходы студента', onTap: () => context.open('budget')),
          const FlowRule(),
          const FlowHead('Поддержка'),
          FlowLine(icon: 'people', title: 'Льготы и квоты', detail: 'Права и документы при поступлении', onTap: () => context.open('quotas')),
          FlowLine(icon: 'star', title: 'Стипендии', detail: 'Размеры и условия', onTap: () => context.open('stipend')),
          FlowLine(icon: 'bed', title: 'Жизнь в общежитии', detail: 'Цена, гости, заселение', onTap: () => context.open('dorms')),
          const FlowRule(),
          const FlowHead('Учёба'),
          if (chosen) FlowLine(icon: 'schedule', title: 'Расписание', detail: group, onTap: () => context.open('group', {'group': group})),
          if (chosen) FlowLine(icon: 'session', title: 'Зачёты и экзамены', onTap: () => context.open('session')),
          if (chosen) FlowLine(icon: 'academic', title: 'Каникулы и праздники', onTap: () => context.open('academic')),
          FlowLine(icon: 'lecture', title: 'Предметы по курсам', onTap: () => context.open('plan')),
          const FlowRule(),
          const FlowHead('Связь'),
          FlowLine(icon: 'phone', title: 'Приёмная комиссия и факультеты', onTap: () => context.open('admission-contacts')),
          FlowLine(icon: 'phone', title: 'Дирекция студгородка', detail: dormOffice, chevron: false, onTap: () => openLink(context, phoneLink(dormOffice))),
          FlowLine(icon: 'send', title: 'Официальные каналы', onTap: () => context.open('links')),
        ]);
      },
    );
  }
}

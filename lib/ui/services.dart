import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import '../domain/brand.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'derived.dart';
import 'icon_pad.dart';
import 'icons.dart';
import 'scope.dart';
import 'season_sky.dart';
import 'settings_group.dart';
import 'theme.dart';
import 'widgets.dart';
import 'type_settings.dart';

class Service {
  const Service(this.route, this.icon, this.name, this.detail, this.section, {this.isNew = false});
  final String route;
  final String icon;
  final String name;
  final String detail;
  final String section;
  final bool isNew;
}

const services = <Service>[
  Service('gradebook', 'gradebook', 'Зачётная книжка', 'Оценки по семестрам', 'Учёба'),
  Service('student-card', 'card', 'Студенческий билет', 'Данные студента', 'Учёба'),
  Service('knowledge', 'knowledge', 'Банк знаний', 'Конспекты, билеты и шпоры от студентов', 'Учёба'),
  Service('session', 'session', 'Сессия', 'Экзамены, зачёты и подготовка', 'Учёба'),
  Service('deadlines', 'deadline', 'Дедлайны', 'Сроки сдачи и напоминания', 'Учёба'),
  Service('notes', 'note', 'Заметки', 'Записи к парам и свои', 'Учёба'),
  Service('load', 'chart', 'Нагрузка недели', 'Пары и часы по дням', 'Учёба'),
  Service('results', 'result', 'Итог сессии', 'Оценки и средний балл', 'Учёба'),
  Service('attendance', 'check', 'Мои пропуски', 'Был или не был, лимиты по предметам', 'Учёба'),
  Service('subjects', 'lecture', 'Предметы', 'Короткие имена, цвета, лабораторные', 'Учёба'),
  Service('plan', 'knowledge', 'Предметы по курсам', 'Экзамены, часы и преподаватели', 'Учёба'),
  Service('academic', 'academic', 'Праздники и график', 'Выходные, сессия и каникулы', 'Учёба'),
  Service('journal', 'checklist', 'Журнал преподавателя', 'Лабораторные, посещения, зачёты', 'Учёба'),
  Service('own-lessons', 'plus', 'Свои занятия', 'Кружки, секции, репетиторы', 'Учёба'),
  Service('rooms', 'room', 'Аудитории', 'Свободные сейчас и занятость по дням', 'Кампус'),
  Service('teachers', 'teacher', 'Преподаватели', 'Где и когда ведёт пары', 'Кампус'),
  Service('campus', 'campus', 'Карта кампуса', 'Корпуса, кабинеты и маршруты', 'Кампус', isNew: true),
  Service('library', 'knowledge', 'Библиотека', 'Часы, продление, каталог', 'Кампус', isNew: true),
  Service('food', 'food', 'Столовая и буфеты', 'Где поесть и цены', 'Кампус'),
  Service('communities', 'people', 'Сообщества', 'Обсуждения групп и кафедр', 'Вместе'),
  Service('polls', 'checklist', 'Опросы', 'Голосования в группе', 'Вместе'),
  Service('compare', 'swap', 'Сравнение', 'Когда оба свободны', 'Вместе'),
  Service('news', 'bell', 'Новости', 'События и конкурсы университета', 'Полезное', isNew: true),
  Service('help', 'phone', 'Куда обратиться', 'Отделы, телефоны, аудитории', 'Полезное', isNew: true),
  Service('pay', 'wallet', 'Оплата', 'Общежитие и обучение по QR-коду', 'Полезное'),
  Service('dorms', 'bed', 'Общежития', 'Цена, правила, заселение', 'Полезное'),
  Service('stipend', 'star', 'Стипендии', 'Размеры и прогноз по сессии', 'Полезное'),
  Service('aid', 'people', 'Матподдержка', 'Кому положена и какие документы', 'Полезное', isNew: true),
  Service('budget', 'chart', 'Бюджет месяца', 'Доходы и расходы', 'Полезное'),
  Service('admission', 'compass', 'Поступающим', 'Направления, баллы, документы, сроки', 'Полезное'),
  Service('parents', 'people', 'Родителям', 'Оплата, поддержка, телефоны', 'Полезное'),
  Service('links', 'link', 'Полезные ссылки', 'Каналы, общежитие, поступление', 'Полезное'),
];

List<Service> servicesOf(AppController app) => [
      for (final s in services)
        if (serviceVisible(s.route, app.features.value) && (s.route != 'journal' || app.store.prefs.value.activeTeacher.isNotEmpty || app.store.journal.value.classes.isNotEmpty)) s,
    ];

const serviceSections = ['Учёба', 'Кампус', 'Вместе', 'Полезное'];

class ServicesTab extends StatefulWidget {
  const ServicesTab({super.key});

  @override
  State<ServicesTab> createState() => _ServicesTabState();
}

class _ServicesTabState extends State<ServicesTab> {
  bool _editing = false;

  void _toggle(Service s) {
    final store = context.app.store;
    final current = store.prefs.value.quickServices;
    final has = current.contains(s.route);
    store.setPrefs((p) => p.copyWith(quickServices: has ? [for (final r in current) if (r != s.route) r] : [...current, s.route]));
    showToast(context, has ? '«${s.name}» убран из избранного' : '«${s.name}» в избранном');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final app = context.app;
    return GroupedBackground(
      child: SeasonTab(tab: app.tab, index: 2, child: SafeArea(
        bottom: false,
        child: Derived<(Features, List<String>, int, bool, bool)>(
          listenable: Listenable.merge([app.features, app.store.prefs, app.store.notes, app.store.journal]),
          read: () => (app.features.value, app.store.prefs.value.quickServices, app.store.notes.value.length, app.store.prefs.value.activeTeacher.isNotEmpty, app.store.journal.value.classes.isNotEmpty),
          builder: (context, state) {
            final favourites = state.$2;
            final noteCount = state.$3;
            final visible = servicesOf(app);
            final picked = [for (final s in visible) if (favourites.contains(s.route)) s];
            Widget row(Service s) {
              final detail = s.route == 'notes' && noteCount > 0 ? '$noteCount ${plural(noteCount, 'заметка', 'заметки', 'заметок')} на телефоне' : s.detail;
              return _ServiceRow(
                service: s,
                detail: detail,
                onTap: () => _editing ? _toggle(s) : context.open(s.route),
                trailing: _editing ? AppIcon('star', size: 20, color: favourites.contains(s.route) ? c.link : c.axis) : null,
              );
            }

            final sections = [
              for (final section in serviceSections)
                (section, [for (final s in visible) if (s.section == section && (_editing || !favourites.contains(s.route))) s]),
            ];
            return ListView(
              padding: EdgeInsets.fromLTRB(groupedSide, 0, groupedSide, 16 + MediaQuery.paddingOf(context).bottom),
              children: [
                SizedBox(height: garlandSpace(context)),
                const ScreenTitle('Сервисы', horizontal: 0),
                const SizedBox(height: 4),
                SearchEntry(onTap: () => context.open('search')),
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.center, children: [
                    const Expanded(child: Padding(padding: EdgeInsets.only(left: 16, top: 8, bottom: 8), child: _GroupTitle('Избранное'))),
                    Tap(
                      onTap: () => setState(() => _editing = !_editing),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Padding(padding: const EdgeInsets.only(left: 16, right: 16), child: Align(alignment: Alignment.centerRight, widthFactor: 1, child: Text(TypeSettings.caps(_editing ? 'Готово' : 'Изменить'), style: T.sectionLabel.copyWith(color: c.link)))),
                      ),
                    ),
                  ]),
                ),
                if (_editing)
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text('Нажмите на звёздочку, чтобы добавить сервис в избранное.'.cased, style: T.caption.copyWith(color: c.muted)))
                else if (picked.isNotEmpty)
                  SettingsGroup(top: 0, children: [for (final s in picked) row(s)])
                else
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text('Нажмите «Изменить», чтобы собрать избранные сервисы.'.cased, style: T.caption.copyWith(color: c.muted))),
                for (final section in sections)
                  if (section.$2.isNotEmpty) SettingsGroup(title: section.$1, top: 16, children: [for (final s in section.$2) row(s)]),
              ],
            );
          },
        ),
      )),
    );
  }
}

class _ServiceRow extends StatelessWidget {
  const _ServiceRow({required this.service, required this.detail, required this.onTap, this.trailing});
  final Service service;
  final String detail;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Tap(
      label: service.name,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: [
              IconPad(service.icon, size: 36, iconSize: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(service.name.cased, style: T.subject.copyWith(color: c.text)),
                        if (service.isNew)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(color: c.tint, borderRadius: BorderRadius.circular(8)),
                            child: Text('Новое'.cased, style: T.microSemi.copyWith(color: c.link)),
                          ),
                      ],
                    ),
                    Text(detail.cased, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.micro.copyWith(color: c.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing ?? AppIcon('chevron', size: 16, color: c.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(TypeSettings.caps(text), style: T.sectionLabel.copyWith(color: context.pal.muted));
}

class SearchEntry extends StatelessWidget {
  const SearchEntry({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Tap(
      label: 'Поиск преподавателей, аудиторий и групп',
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: surfaceDecoration(c, groupRadius),
        child: Row(children: [
          AppIcon('search', size: 20, color: c.muted),
          const SizedBox(width: 10),
          Expanded(child: Text('Найти сервис или человека'.cased, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.bodyLink.copyWith(fontWeight: FontWeight.w400, color: c.muted))),
        ]),
      ),
    );
  }
}

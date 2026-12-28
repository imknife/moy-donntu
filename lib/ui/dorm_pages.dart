import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/dorms.dart';
import '../domain/payments.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'deadline_sheet.dart';
import 'flow_page.dart';
import 'not_found.dart';
import 'pay_page.dart';
import 'scope.dart';
import 'theme.dart';
import 'widgets.dart';

String tariffNote(DateTime today) => ymd(today).compareTo(tariffEnd) > 0 ? 'в месяц до 31 декабря 2026, новой цены пока нет' : 'в месяц до 31 декабря 2026';

class DormsPage extends StatelessWidget {
  const DormsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ListenableBuilder(
      listenable: Listenable.merge([app.store.applicant, app.clock]),
      builder: (context, _) {
        final own = dormOf(app.store.applicant.value.dorm);
        final now = dormNow(app.clock.value.minute);
        return FlowPage(title: 'Общежития', detail: 'Цена ${tariffNote(app.clock.value.today)}', children: [
          if (own != null) NextStrip(label: 'Моё общежитие, № ${own.number}', title: now.title, value: now.value, onTap: () => context.open('dorm', {'number': '${own.number}'})),
          for (final d in dorms)
            FlowLine(
              lead: LeadMark('${d.number}'),
              title: d.address.isEmpty ? d.title : d.address,
              detail: '${kopecks(d.autumn)}${d.note.isEmpty ? '' : ', ${d.note}'}',
              onTap: () => context.open('dorm', {'number': '${d.number}'}),
            ),
          const FlowRule(),
          const FlowHead('Кому первым'),
          FlowLine(icon: 'people', title: 'Льготы и квоты', detail: 'Сиротам, инвалидам и другим льготникам место дают первым', onTap: () => context.open('quotas')),
          FlowLine(icon: 'phone', title: 'Дирекция студгородка', detail: 'ул. Артёма, 131\n$dormOffice', chevron: false, onTap: () => openLink(context, phoneLink(dormOffice))),
          FlowLine(icon: 'link', title: 'Об общежитиях на сайте', onTap: () => openLink(context, dormAboutUrl)),
        ]);
      },
    );
  }
}

class DormPage extends StatefulWidget {
  const DormPage({super.key, required this.number});
  final int number;

  @override
  State<DormPage> createState() => _DormPageState();
}

class _DormPageState extends State<DormPage> {
  static const _terms = [1, 5, 10];
  int _term = 0;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final dorm = dormOf(widget.number);
    if (dorm == null) return const FlowPage(title: 'Общежитие', children: [NothingFound(hint: '')]);
    return ListenableBuilder(
      listenable: Listenable.merge([app.store.applicant, app.clock]),
      builder: (context, _) {
        final c = context.pal;
        final who = app.store.applicant.value;
        final now = dormNow(app.clock.value.minute);
        final own = who.dorm == dorm.number;
        final months = _terms[_term];
        final left = settling.where((s) => who.done.contains(s.$1)).length;
        return FlowPage(title: '№ ${dorm.number}', detail: ['Общежитие', if (dorm.address.isNotEmpty) dorm.address].join(', '), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text(kopecks(dorm.autumn * months), style: T.display.copyWith(color: c.text, height: 1.15))),
              Text(months == 1 ? tariffNote(app.clock.value.today) : 'за $months ${plural(months, 'месяц', 'месяца', 'месяцев')} по ${kopecks(dorm.autumn)}', style: T.body.copyWith(color: c.muted)),
              const VGap(12),
              SegmentedPill(options: [for (final m in _terms) '$m мес.'], value: _term, height: 40, onChanged: (v) => setState(() => _term = v)),
              const VGap(12),
              Row(children: [
                Expanded(child: PrimaryButton(label: 'Оплатить', onTap: () => context.open('pay', {'dorm': '${dorm.number}'}))),
                const SizedBox(width: 8),
                Expanded(child: PrimaryButton(label: 'Напомнить', secondary: true, onTap: () => showDeadlineSheet(context, title: 'Оплатить общежитие № ${dorm.number}'))),
              ]),
            ]),
          ),
          if (dorm.parts.isNotEmpty) ...[
            const FlowHead('Из чего цена'),
            for (final (name, value) in dorm.parts) FlowFact(name, kopecks(value), share: value / dorm.parts.first.$2),
          ],
          const FlowRule(),
          FlowHead('Вход и гости', value: now.title),
          for (final (name, value) in dormHours) FlowFact(name, value),
          const FlowRule(),
          FlowHead('Заселение', value: '$left из ${settling.length}'),
          FlowSteps(steps: [
            for (final (key, title, detail) in settling)
              FlowStep(
                title: title,
                detail: detail,
                done: who.done.contains(key),
                onMark: () {
                  HapticFeedback.selectionClick();
                  app.store.setApplicant(who.toggleDone(key));
                },
              ),
          ]),
          const FlowRule(),
          const FlowHead('Нельзя'),
          for (final ban in dormBans) FlowDot(ban),
          const FlowRule(),
          const FlowHead('Полезно знать'),
          for (final (title, detail) in dormFacts) FlowLine(title: title, detail: detail),
          const FlowRule(),
          FlowLine(
            icon: own ? 'check' : 'bed',
            title: own ? 'Это моё общежитие' : 'Я живу здесь',
            chevron: false,
            onTap: () {
              HapticFeedback.selectionClick();
              app.store.setApplicant(who.copyWith(dorm: own ? 0 : dorm.number));
            },
          ),
          if (dorm.phone.isNotEmpty) FlowLine(icon: 'phone', title: dorm.phone, chevron: false, onTap: () => openLink(context, phoneLink(dorm.phone))),
          if (dorm.address.isNotEmpty) FlowLine(icon: 'pin', title: 'Открыть на карте', chevron: false, onTap: () => openLink(context, dorm.map)),
          FlowLine(icon: 'file', title: 'Бланк договора и ордера', onTap: () => openLink(context, dormContractUrl)),
          FlowLine(icon: 'file', title: 'Приказ о цене', onTap: () => openLink(context, tariffUrl)),
          FlowLine(icon: 'file', title: 'Правила проживания', onTap: () => openLink(context, dormRulesUrl)),
        ]);
      },
    );
  }
}

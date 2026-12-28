import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/admission.dart';
import '../domain/quotas.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'flow_page.dart';
import 'pay_page.dart';
import 'scope.dart';

String quotaLine(QuotaPlaces p) => [
      if (p.main > 0) '${p.main} ${plural(p.main, 'общее', 'общих', 'общих')}',
      '${p.special} по особой',
      '${p.separate} по отдельной',
      if (p.target > 0) '${p.target} ${plural(p.target, 'целевое', 'целевых', 'целевых')}',
    ].join(', ');

class QuotasPage extends StatefulWidget {
  const QuotasPage({super.key});

  @override
  State<QuotasPage> createState() => _QuotasPageState();
}

class _QuotasPageState extends State<QuotasPage> {
  late bool _picking = context.app.store.applicant.value.rights.isEmpty;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ValueListenableBuilder<Applicant>(
      valueListenable: app.store.applicant,
      builder: (context, who, _) {
        final plan = QuotaPlan(who.rights);
        void mark(Applicant next) {
          HapticFeedback.selectionClick();
          app.store.setApplicant(next);
        }

        final quotas = [for (final r in plan.rights) if (r != Right.priority) r];
        final rows = [for (final d in who.chosen) (d, quotaPlaces[d.id])];
        return FlowPage(title: 'Льготы и квоты', detail: 'Правила приёма $admissionYear года', children: [
          FlowHead('Что про вас', value: who.rights.isEmpty ? '' : '${plan.cases.length}'),
          for (final s in _picking ? situations : plan.cases) FlowCheck(title: s.title, done: who.rights.contains(s.id), onTap: () => mark(who.toggleRight(s.id))),
          if (!_picking || who.rights.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: PrimaryButton(label: _picking ? 'Показать права' : 'Изменить', secondary: !_picking, onTap: () => setState(() => _picking = !_picking)),
            ),
          if (!_picking && plan.rights.isNotEmpty) ...[
            const FlowRule(),
            const FlowHead('Что это даёт'),
            for (final r in plan.rights) FlowLine(icon: r == Right.priority ? 'star' : 'people', title: rightNames[r]!, detail: rightDetails[r]!),
            if (plan.noExams) const FlowLine(icon: 'exam', title: 'Без экзаменов', detail: 'В пределах отдельной квоты'),
            if (plan.home) FlowLine(icon: 'bed', title: 'Общежитие бесплатно и в первую очередь', detail: 'По личному заявлению', onTap: () => context.open('dorms')),
            if (quotas.isNotEmpty) ...[
              const FlowRule(),
              const FlowHead('Места'),
              for (final (d, p) in rows)
                FlowLine(
                  title: '${d.name}, ${d.faculty}',
                  detail: p == null ? 'Только платно' : [for (final r in quotas) '${rightNames[r]!}: ${p.of(r)}', if (p.main > 0) 'общих мест ${p.main}'].join('\n'),
                ),
              FlowLine(icon: 'search', title: rows.isEmpty ? 'Выбрать направления' : 'Другие направления', onTap: () => context.open('directions')),
            ],
            const FlowRule(),
            FlowHead('Документы', value: '${plan.ready(who.done)} из ${plan.needed}'),
            if (plan.anyProof) ...[
              const FlowNote('Одно на выбор'),
              for (final p in serviceProof) FlowCheck(title: paperNames[p]!, done: who.done.contains('q-${p.name}'), onTap: () => mark(who.toggleDone('q-${p.name}'))),
              if (plan.papers.isNotEmpty) const FlowNote('И ещё'),
            ],
            for (final p in plan.papers) FlowCheck(title: paperNames[p]!, done: who.done.contains('q-${p.name}'), onTap: () => mark(who.toggleDone('q-${p.name}'))),
            const FlowRule(),
            const FlowHead('Сроки', value: '$admissionYear год'),
            const FlowFact('Документы о праве', 'до 25 июля'),
            const FlowFact('Согласие на зачисление', 'до 1 августа, 12:00'),
            const FlowFact('Приказ', '3 августа'),
          ],
          const FlowRule(),
          const FlowHead('Целевое обучение'),
          for (final (i, (title, detail)) in targetSteps.indexed) FlowLine(lead: LeadMark('${i + 1}'), title: title, detail: detail),
          FlowLine(icon: 'link', title: 'Инструкция ДонНТУ', onTap: () => openLink(context, targetUrl)),
          const FlowRule(),
          FlowLine(icon: 'file', title: 'Образцы справок', onTap: () => openLink(context, quotaFormsUrl)),
          FlowLine(icon: 'file', title: 'Правила приёма', onTap: () => openLink(context, quotaRulesUrl)),
          FlowLine(icon: 'file', title: 'Закон об образовании, статья 71', onTap: () => openLink(context, quotaLawUrl)),
          FlowLine(icon: 'phone', title: 'Спросить приёмную комиссию', onTap: () => context.open('admission-contacts')),
        ]);
      },
    );
  }
}

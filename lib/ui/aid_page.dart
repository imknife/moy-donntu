import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_controller.dart';
import '../domain/admission.dart';
import '../domain/aid.dart';
import '../domain/deadline.dart';
import '../domain/time_utils.dart';
import 'admission_page.dart' show money;
import 'common.dart';
import 'flow_page.dart';
import 'pay_page.dart';
import 'scope.dart';
import 'sheet.dart';

bool hasDeadline(AppController app, String id) => app.store.deadlines.value.any((d) => d.id == id);

void toggleDeadline(BuildContext context, {required String id, required String title, required DateTime due, String details = ''}) {
  final app = context.app;
  if (hasDeadline(app, id)) {
    context.open('deadlines');
    return;
  }
  app.store.saveDeadline(Deadline(id: id, title: title, due: ymd(due), createdAt: DateTime.now().toUtc().toIso8601String(), details: details));
  showToast(context, 'Добавлено в дедлайны', action: 'Вернуть', onAction: () => app.store.removeDeadline(id));
}

String _paper(AidGround g, int i) => 'a-${g.id}-$i';

Future<void> _refusals(BuildContext context) => showAppSheet<void>(
      context,
      title: 'Почему отказывают',
      builder: (_) => const Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FlowDot('Нет основания из списка'),
        FlowDot('Не хватает документов'),
        FlowDot('Опечатки и исправления'),
        FlowDot('Закончились деньги'),
        FlowNote('Апелляцию подают на следующий рабочий день в канцелярию'),
      ]),
    );

class AidPage extends StatelessWidget {
  const AidPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ListenableBuilder(
      listenable: Listenable.merge([app.clock, app.store.deadlines, app.store.applicant]),
      builder: (context, _) {
        final window = aidWindow(app.clock.value.today);
        final id = 'aid-${ymd(window.from)}';
        final who = app.store.applicant.value;
        return FlowPage(title: 'Матподдержка', detail: 'Очная форма', children: [
          NextStrip(
            label: 'Ближайшее рассмотрение',
            title: spanLabel(window.from, window.to),
            value: hasDeadline(app, id) ? 'В дедлайнах' : 'Добавить в дедлайны',
            onTap: () => toggleDeadline(context, id: id, title: 'Заявление на матподдержку', due: window.from, details: 'Отнести в деканат с документами'),
          ),
          for (final rate in AidRate.values) ...[
            FlowHead(rate.title),
            FlowTiles([
              for (final g in aidGrounds)
                if (g.rate == rate)
                  FlowTile(
                    icon: g.icon,
                    title: g.short,
                    value: 'до ${money(g.limit)}',
                    note: switch ([for (var i = 0; i < g.papers.length; i++) if (who.done.contains(_paper(g, i))) i].length) { 0 => '', final n => '$n из ${g.papers.length}' },
                    onTap: () => context.open('aid-ground', {'id': '${g.id}'}),
                  ),
            ]),
          ],
          const FlowRule(),
          const FlowHead('Как получить'),
          const FlowTrack([('file', 'Бланк'), ('room', 'Деканат'), ('people', 'Комиссия'), ('card', 'Карта')]),
          FlowLine(icon: 'file', title: 'Приказ и бланк', onTap: () => openLink(context, aidUrl)),
          FlowLine(icon: 'info', title: 'Почему отказывают', onTap: () => _refusals(context)),
          FlowLine(icon: 'phone', title: 'Спросить в профкоме', onTap: () => context.open('help')),
        ]);
      },
    );
  }
}

class AidGroundPage extends StatelessWidget {
  const AidGroundPage({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final ground = aidGround(id);
    if (ground == null) return const AidPage();
    return ValueListenableBuilder<Applicant>(
      valueListenable: app.store.applicant,
      builder: (context, who, _) {
        final ready = [for (var i = 0; i < ground.papers.length; i++) if (who.done.contains(_paper(ground, i))) i].length;
        final wages = ground.halves.isEven ? '${ground.halves ~/ 2}' : '${ground.halves ~/ 2},5';
        return FlowPage(title: 'До ${money(ground.limit)}', detail: ground.title, children: [
          if (ground.note.isNotEmpty) FlowNote(ground.note),
          FlowTiles([
            FlowTile(icon: 'sync', title: ground.rate.title),
            if (ground.rate == AidRate.event) const FlowTile(icon: 'deadline', title: 'Подать за 6 месяцев') else FlowTile(icon: 'wallet', title: 'Прожиточный минимум', note: '× $wages'),
          ]),
          const FlowRule(),
          FlowHead('Документы', value: '$ready из ${ground.papers.length}'),
          for (final (i, p) in ground.papers.indexed)
            FlowCheck(
              title: p,
              done: who.done.contains(_paper(ground, i)),
              onTap: () {
                HapticFeedback.selectionClick();
                app.store.setApplicant(who.toggleDone(_paper(ground, i)));
              },
            ),
          const FlowRule(),
          FlowLine(icon: 'file', title: 'Приказ и бланк заявления', onTap: () => openLink(context, aidUrl)),
          FlowLine(icon: 'link', title: 'Прожиточный минимум', detail: '${money(livingWage)} в $livingWageYear году', onTap: () => openLink(context, livingWageUrl)),
        ]);
      },
    );
  }
}

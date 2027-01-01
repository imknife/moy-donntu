import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/schedule_model.dart';
import '../domain/admission.dart';
import '../domain/dorms.dart';
import '../domain/models.dart';
import '../domain/session_result.dart';
import '../domain/stipend.dart';
import '../domain/time_utils.dart';
import 'admission_page.dart' show money;
import 'aid_page.dart';
import 'common.dart';
import 'flow_page.dart';
import 'pay_page.dart';
import 'results_page.dart';
import 'scope.dart';
import 'sheet.dart';
import 'theme.dart';

int? stipendOf(SessionTotals totals) => stipendFor([for (final r in totals.rows) (r.kind, r.mark)]);

String stipendLabel(int value) => value == 0 ? 'Не будет из-за тройки или долга' : '${money(value)} в месяц';

DateTime? _scholarshipDue(ScheduleModel? model, DateTime today) {
  for (final p in model?.pkg.calendar?.periods ?? const <Period>[]) {
    final end = p.kind == 'exams' ? parseYmd(p.to) : null;
    if (end == null) continue;
    final due = addDays(end, 7);
    if (!due.isBefore(today) && due.difference(today).inDays < 60) return due;
  }
  return null;
}

class StipendPage extends StatelessWidget {
  const StipendPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ListenableBuilder(
      listenable: Listenable.merge([app.model, app.store.results, app.store.deadlines, app.clock]),
      builder: (context, _) {
        final model = app.model.value;
        final totals = SessionTotals(model == null ? const [] : resultRows(model, app.store.results.value, app.clock.value.today));
        final value = stipendOf(totals);
        return FlowPage(title: 'Стипендии', detail: 'Бюджет, размеры с января 2026 года', children: [
          if (totals.rows.isNotEmpty)
            NextStrip(
              label: value == null ? 'После этой сессии' : 'По вашим оценкам',
              title: value == null ? 'До ${money(stipendBest)} в месяц' : stipendLabel(value),
              value: value == null ? 'Прикинуть по оценкам' : 'Итог сессии',
              onTap: () => context.open('results'),
            ),
          for (final (i, (sum, title, detail)) in stipends.indexed)
            FlowBar(title: title, detail: stipendHints[i], value: money(sum), share: sum / stipends.last.$1, onTap: () => showAppSheet<void>(context, title: title, builder: (_) => FlowNote('$detail. ${money(sum)} в месяц'))),
          const FlowRule(),
          if (_scholarshipDue(model, app.clock.value.today) case final due?)
            FlowLine(
              icon: 'deadline',
              title: 'Подать на повышенную',
              detail: 'Документы в деканат до ${formatDayDate(due)}${hasDeadline(app, 'pgas-${ymd(due)}') ? ', в дедлайнах' : ''}',
              onTap: () => toggleDeadline(context, id: 'pgas-${ymd(due)}', title: 'Подать на повышенную стипендию', due: due, details: 'Заявление и документы в деканат'),
            ),
          FlowTiles([
            FlowTile(icon: 'coins', title: 'Матподдержка', onTap: () => context.open('aid')),
            FlowTile(icon: 'shield', title: 'Льготы и квоты', onTap: () => context.open('quotas')),
            FlowTile(icon: 'chart', title: 'Бюджет месяца', onTap: () => context.open('budget')),
            FlowTile(icon: 'file', title: 'Приказ о размерах', onTap: () => openLink(context, stipendUrl)),
          ]),
          FlowLine(icon: 'link', title: 'Стипендии и поддержка на сайте', onTap: () => openLink(context, grantsUrl)),
        ]);
      },
    );
  }
}

Future<void> askAmount(BuildContext context, {required String title, required int value, required ValueChanged<int> onSave, List<int> hints = const []}) {
  final field = TextEditingController(text: value == 0 ? '' : '$value');
  return showAppSheet<void>(
    context,
    title: title,
    builder: (ctx) {
      final c = ctx.pal;
      void save([int? amount]) {
        onSave(amount ?? int.tryParse(field.text) ?? 0);
        Navigator.of(ctx).pop();
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (hints.isNotEmpty) ...[
          Wrap(spacing: 8, runSpacing: 8, children: [for (final h in hints) SheetChip(label: money(h), selected: h == value, onTap: () => save(h))]),
          const VGap(12),
        ],
        TextField(
          controller: field,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
          onSubmitted: (_) => save(),
          style: T.title.copyWith(color: c.text),
          decoration: InputDecoration(hintText: 'Сумма', suffixText: '₽', filled: true, fillColor: c.background, border: OutlineInputBorder(borderRadius: rounded(14), borderSide: BorderSide.none)),
        ),
        const VGap(10),
        PrimaryButton(label: 'Сохранить', onTap: save),
      ]);
    },
  );
}

class BudgetPage extends StatelessWidget {
  const BudgetPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ValueListenableBuilder<Applicant>(
      valueListenable: app.store.applicant,
      builder: (context, who, _) {
        final c = context.pal;
        final dorm = dormOf(who.dorm);
        final rent = dorm == null ? 0 : (dorm.autumn / 100).ceil();
        final totals = budgetTotals(who.budget, dorm: rent);
        final left = totals.income - totals.spend;
        Widget line(String key, String title, {List<int> hints = const []}) {
          final value = who.budget[key] ?? 0;
          return FlowLine(
            title: title,
            end: value == 0 ? 'Указать' : money(value),
            onTap: () => askAmount(context, title: title, value: value, hints: hints, onSave: (v) => app.store.setApplicant(app.store.applicant.value.withMoney(key, v))),
            chevron: false,
          );
        }

        return FlowPage(title: 'Бюджет месяца', children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(left < 0 ? 'Не хватает' : 'Останется', style: T.body.copyWith(color: c.muted)),
              FittedBox(fit: BoxFit.scaleDown, child: Text(money(left.abs()), style: T.display.copyWith(color: left < 0 ? c.danger : c.text, height: 1.15))),
              const VGap(10),
              Semantics(
                label: 'Расходы ${money(totals.spend)} из ${money(totals.income)}',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(value: totals.income == 0 ? 0 : (totals.spend / totals.income).clamp(0.0, 1.0), minHeight: 8, color: left < 0 ? c.danger : c.link, backgroundColor: c.track),
                ),
              ),
            ]),
          ),
          FlowHead('Доходы', value: money(totals.income)),
          for (final (key, title) in budgetIncomes) line(key, title, hints: key == 'stipend' ? const [stipendGood, stipendBest, stipendPlus, stipendSocial] : const []),
          const FlowRule(),
          FlowHead('Расходы', value: money(totals.spend)),
          FlowLine(title: dorm == null ? 'Общежитие' : dorm.title, end: dorm == null ? 'Выбрать' : money(rent), chevron: false, onTap: () => dorm == null ? context.open('dorms') : context.open('dorm', {'number': '${dorm.number}'})),
          for (final (key, title) in budgetSpends) line(key, title),
          const FlowRule(),
          FlowLine(icon: 'star', title: 'Стипендии', onTap: () => context.open('stipend')),
          FlowLine(icon: 'food', title: 'Цены в столовой', onTap: () => context.open('food')),
        ]);
      },
    );
  }
}

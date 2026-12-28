import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/campus_places.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'derived.dart';
import 'flow_page.dart';
import 'scope.dart';
import 'sheet.dart';
import 'theme.dart';
import 'type_settings.dart';

class FoodPage extends StatelessWidget {
  const FoodPage({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: context.app.store.campus,
        builder: (context, notes, _) => FlowPage(title: 'Столовая', detail: 'и буфеты в корпусах', children: [
          const FlowHead('Где поесть'),
          for (final f in foodPlaces)
            FlowLine(
              icon: 'food',
              title: '${f.title}, корпус ${f.building}',
              detail: '${f.seats} ${plural(f.seats, 'место', 'места', 'мест')}',
              onTap: () => context.open('campus', {'building': f.building}),
            ),
          const FlowRule(),
          for (final (i, (title, dishes)) in canteenMenu.indexed) ...[
            FlowHead(i == 0 ? 'Меню корпуса 8: $title'.toLowerCase().replaceFirst('меню', 'Меню') : title),
            for (final dish in dishes) _dish(context, notes, dish),
          ],
        ]),
      );

  Widget _dish(BuildContext context, CampusNotes notes, String dish) {
    final c = context.pal;
    final price = notes.price(dish);
    return Tap(
      label: price == null ? '$dish, указать цену' : '$dish, $price ₽',
      onTap: () => _edit(context, dish, price),
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Row(children: [
          Expanded(child: Text(dish, style: T.subject.copyWith(color: c.text))),
          const SizedBox(width: 12),
          Text(price == null ? 'цена'.cased : '$price\u00a0₽', style: price == null ? T.caption.copyWith(color: c.muted) : T.subject.copyWith(color: c.link, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }

  Future<void> _edit(BuildContext context, String dish, int? price) {
    final field = TextEditingController(text: price == null ? '' : '$price');
    final store = context.app.store;
    return showAppSheet<void>(
      context,
      title: dish,
      builder: (ctx) {
        final c = ctx.pal;
        void save() {
          store.setCampus(store.campus.value.withPrice(dish, int.tryParse(field.text)));
          Navigator.of(ctx).pop();
        }

        return Column(children: [
          TextField(
            controller: field,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
            onSubmitted: (_) => save(),
            style: T.title.copyWith(color: c.text),
            decoration: InputDecoration(hintText: 'Цена', suffixText: '₽', filled: true, fillColor: c.background, border: OutlineInputBorder(borderRadius: rounded(14), borderSide: BorderSide.none)),
          ),
          const VGap(10),
          PrimaryButton(label: 'Сохранить', onTap: save),
        ]);
      },
    );
  }
}

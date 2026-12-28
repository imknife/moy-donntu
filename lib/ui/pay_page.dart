import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/dorms.dart';
import '../domain/payments.dart';
import 'common.dart';
import 'derived.dart';
import 'icons.dart';
import 'scope.dart';
import 'settings_group.dart';
import 'sheet.dart';
import 'theme.dart';
import 'widgets.dart';

Future<void> openLink(BuildContext context, String url) async {
  var opened = false;
  try {
    opened = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {
    opened = false;
  }
  if (!opened && context.mounted) showToast(context, 'Не удалось открыть');
}

class ContactRow extends StatelessWidget {
  const ContactRow({super.key, required this.icon, required this.title, required this.url, this.detail});
  final String icon;
  final String title;
  final String? detail;
  final String url;

  @override
  Widget build(BuildContext context) => SettingsRow(icon: icon, title: title, detail: detail, trailing: const SizedBox.shrink(), onTap: () => openLink(context, url));
}

class CopyRow extends StatelessWidget {
  const CopyRow({super.key, required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Tap(
      label: 'Скопировать: $label',
      onTap: () async {
        await Clipboard.setData(ClipboardData(text: value));
        if (context.mounted) showToast(context, 'Скопировано');
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: T.micro.copyWith(color: c.muted)),
              Text(value, style: T.subject.copyWith(color: c.text)),
            ]),
          ),
          const SizedBox(width: 12),
          AppIcon('copy', size: 18, color: c.muted),
        ]),
      ),
    );
  }
}

class QrPainter extends CustomPainter {
  const QrPainter(this.code);
  final List<int> code;

  @override
  void paint(Canvas canvas, Size size) {
    final n = code.length;
    final step = size.shortestSide / n;
    final ink = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    for (var row = 0; row < n; row++) {
      var column = 0;
      while (column < n) {
        if (code[row] >> (n - 1 - column) & 1 == 0) {
          column++;
          continue;
        }
        final start = column;
        while (column < n && code[row] >> (n - 1 - column) & 1 == 1) {
          column++;
        }
        canvas.drawRect(Rect.fromLTRB(start * step, row * step, column * step, (row + 1) * step), ink);
      }
    }
  }

  @override
  bool shouldRepaint(QrPainter old) => old.code != code;
}

Future<Uint8List> qrPicture(PayWay way) async {
  const cell = 24.0;
  const margin = cell * 4;
  final side = way.code.length * cell + margin * 2;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..drawRect(Rect.fromLTWH(0, 0, side, side), Paint()..color = Colors.white);
  canvas.translate(margin, margin);
  QrPainter(way.code).paint(canvas, Size.square(side - margin * 2));
  final image = await recorder.endRecording().toImage(side.round(), side.round());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

class PayPage extends StatefulWidget {
  const PayPage({super.key, this.study = false, this.dorm = 0});
  final int dorm;
  final bool study;

  @override
  State<PayPage> createState() => _PayPageState();
}

class _PayPageState extends State<PayPage> {
  late bool _dorm = !widget.study;
  bool _psb = false;
  late int _number = widget.dorm > 0 ? widget.dorm : context.app.store.applicant.value.dorm;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final app = context.app;
    final way = _psb ? psbAll : (_dorm ? sberDorm : sberStudy);
    final purpose = payPurpose(dorm: _dorm, name: app.store.prefs.value.displayName, group: app.store.selection.value.group, number: _number == 0 ? '' : '$_number');
    final own = dormOf(_number);
    return GroupedPage(title: 'Оплата', children: [
      SegmentedPill(options: const ['Общежитие', 'Обучение'], value: _dorm ? 0 : 1, height: 40, onChanged: (v) => setState(() => _dorm = v == 0)),
      const VGap(12),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: surfaceDecoration(c, groupRadius),
        child: Column(children: [
          SegmentedPill(options: const ['Сбербанк', 'ПСБ'], value: _psb ? 1 : 0, height: 36, onChanged: (v) => setState(() => _psb = v == 1)),
          const VGap(16),
          Semantics(
            label: 'QR-код, ${way.bank}, ${way.title.toLowerCase()}',
            image: true,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 248),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: Colors.white, borderRadius: rounded(14)),
              child: AspectRatio(aspectRatio: 1, child: CustomPaint(painter: QrPainter(way.code))),
            ),
          ),
          const VGap(12),
          Text(payReceiver, textAlign: TextAlign.center, style: T.caption.copyWith(color: c.muted)),
          const VGap(16),
          PrimaryButton(label: 'Открыть ${way.bank}', onTap: () => openLink(context, way.url)),
          PrimaryButton(
            label: 'Отправить QR-код',
            secondary: true,
            onTap: () async => app.sharing.files([(name: 'QR ${way.bank} ${way.title}.png', mime: 'image/png', bytes: await qrPicture(way))]),
          ),
        ]),
      ),
      if (_dorm) ...[
        const VGap(16),
        Padding(padding: const EdgeInsets.only(left: 4, bottom: 8), child: Text('Номер общежития', style: T.captionSemi.copyWith(color: c.muted))),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final d in dorms) SheetChip(label: '${d.number}', selected: d.number == _number, onTap: () => setState(() => _number = d.number == _number ? 0 : d.number))]),
      ],
      SettingsGroup(title: 'Реквизиты', top: 16, children: [
        if (_dorm && own != null) CopyRow(label: 'За месяц, до 31 декабря 2026', value: kopecks(own.autumn).replaceAll('\u00a0₽', '')),
        CopyRow(label: 'Назначение платежа', value: purpose),
        for (final (label, value) in payDetails) CopyRow(label: label, value: value),
      ]),
      if (_dorm)
        SettingsGroup(title: 'Телефоны', top: 16, children: [
          ContactRow(icon: 'phone', title: 'Дирекция студгородка', detail: 'ул. Артёма, 131 · $dormOffice', url: phoneLink(dormOffice)),
          for (final d in dorms)
            if (d.phone.isNotEmpty) ContactRow(icon: 'bed', title: d.title, detail: '${d.address} · ${d.phone}', url: phoneLink(d.phone)),
          SettingsRow(icon: 'info', title: 'Цена, заселение и правила', onTap: () => own == null ? context.open('dorms') : context.open('dorm', {'number': '$_number'})),
        ]),
      SettingsGroup(title: 'На сайте ДонНТУ', top: 16, children: [
        const ContactRow(icon: 'file', title: 'Документы об оплате', url: 'https://donntu.ru/sveden/paid_edu'),
        if (!_dorm) const ContactRow(icon: 'file', title: 'Отсрочка и рассрочка', url: 'https://donntu.ru/sites/default/files/documents/sveden/Poryadok_platn_uslug_30012020.pdf'),
      ]),
    ]);
  }
}

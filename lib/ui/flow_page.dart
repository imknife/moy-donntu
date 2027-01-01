import 'dart:math';

import 'package:flutter/material.dart';

import '../domain/time_utils.dart';
import 'derived.dart';
import 'icon_pad.dart';
import 'icons.dart';
import 'theme.dart';
import 'type_settings.dart';
import 'widgets.dart';

const double _side = 20;
const double _marker = 32;

class FlowPage extends StatelessWidget {
  const FlowPage({super.key, required this.title, required this.children, this.detail = ''});
  final String title;
  final String detail;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, box) {
          return ListView(padding: EdgeInsets.zero, children: [
            const BackBar(title: ''),
            Padding(
              padding: const EdgeInsets.fromLTRB(_side, 0, _side, 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text(title.cased, style: T.display.copyWith(color: c.text, fontSize: 34, height: 1.15))),
                if (detail.isNotEmpty) Text(detail, style: T.body.copyWith(color: c.muted)),
              ]),
            ),
            PhysicalModel(
              color: c.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              child: Container(
                constraints: BoxConstraints(minHeight: max(0, box.maxHeight - 130)),
                padding: EdgeInsets.only(top: 14, bottom: 24 + MediaQuery.paddingOf(context).bottom),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
              ),
            ),
          ]);
        }),
      ),
    );
  }
}

class FlowHead extends StatelessWidget {
  const FlowHead(this.text, {super.key, this.value = ''});
  final String text;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Padding(
      padding: const EdgeInsets.fromLTRB(_side, 14, _side, 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Expanded(child: Text(text.cased, style: T.heading.copyWith(color: c.text))),
        if (value.isNotEmpty) Text(value, style: T.captionMedium.copyWith(color: c.muted)),
      ]),
    );
  }
}

class FlowRule extends StatelessWidget {
  const FlowRule({super.key});

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.fromLTRB(_side, 14, _side, 0), child: Container(height: 1, color: context.pal.hairline));
}

class FlowLine extends StatelessWidget {
  const FlowLine({super.key, required this.title, this.icon, this.lead, this.detail = '', this.end = '', this.onTap, this.chevron = true});
  final String end;
  final String title;
  final String? icon;
  final Widget? lead;
  final String detail;
  final VoidCallback? onTap;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(_side, 8, 16, 8),
        child: Row(children: [
          if (icon != null || lead != null) ...[lead ?? IconPad(icon!, size: 40), const SizedBox(width: 14)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title.cased, style: T.subject.copyWith(color: c.text)),
              if (detail.isNotEmpty) Text(detail, style: T.caption.copyWith(color: c.muted)),
            ]),
          ),
          if (end.isNotEmpty) ...[const SizedBox(width: 12), Text(end, style: T.subject.copyWith(color: c.link, fontWeight: FontWeight.w600))],
          if (onTap != null && chevron) ...[const SizedBox(width: 8), AppIcon('chevron', size: 16, color: c.muted)],
        ]),
      ),
    );
    return onTap == null ? row : Tap(label: [title, if (detail.isNotEmpty) detail, if (end.isNotEmpty) end].join(', '), onTap: onTap!, child: row);
  }
}

class DayLead extends StatelessWidget {
  const DayLead(this.date, {super.key});
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return SizedBox(
      width: 40,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(children: [
          Text('${date.day}', style: T.title.copyWith(color: c.text, height: 1.1)),
          Text(monthsGenitive[date.month - 1].substring(0, 3), style: T.micro.copyWith(color: c.muted)),
        ]),
      ),
    );
  }
}

class NextStrip extends StatelessWidget {
  const NextStrip({super.key, required this.label, required this.title, required this.value, required this.onTap});
  final String label;
  final String title;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
      child: Tap(
        label: '$label, $title, $value',
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          decoration: BoxDecoration(color: c.tint, borderRadius: rounded(12)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: T.captionSemi.copyWith(color: c.link)),
                Text(title, style: T.subject.copyWith(color: c.text, fontWeight: FontWeight.w600)),
                Text(value, style: T.caption.copyWith(color: c.text)),
              ]),
            ),
            const SizedBox(width: 8),
            AppIcon('chevron', size: 16, color: c.link),
          ]),
        ),
      ),
    );
  }
}

class FlowStep {
  const FlowStep({required this.title, this.detail = '', this.done = false, this.progress, this.onTap, this.onMark});
  final String title;
  final String detail;
  final bool done;
  final double? progress;
  final VoidCallback? onTap;
  final VoidCallback? onMark;
}

class FlowSteps extends StatelessWidget {
  const FlowSteps({super.key, required this.steps});
  final List<FlowStep> steps;

  @override
  Widget build(BuildContext context) {
    final current = steps.indexWhere((s) => !s.done);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, s) in steps.indexed) _StepLine(step: s, number: i + 1, current: i == current, first: i == 0, last: i == steps.length - 1, reached: i > 0 && steps[i - 1].done),
    ]);
  }
}

class _StepLine extends StatelessWidget {
  const _StepLine({required this.step, required this.number, required this.current, required this.first, required this.last, required this.reached});
  final FlowStep step;
  final int number;
  final bool current;
  final bool first;
  final bool last;
  final bool reached;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    Widget rail(bool shown, bool lit) => Container(width: 2, color: shown ? (lit ? c.link : c.axis) : null);
    final marker = Container(
      width: _marker,
      height: _marker,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: step.done ? c.link : (current ? c.tint : c.surface),
        border: step.done ? null : Border.all(color: current ? c.link : c.muted, width: current ? 2 : 1.5),
      ),
      child: step.done
          ? AppIcon('check', size: 18, color: c.onLink)
          : FittedBox(fit: BoxFit.scaleDown, child: Text('$number', style: T.captionSemi.copyWith(color: current ? c.link : c.muted))),
    );
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          checked: step.done,
          child: Tap(
            label: step.onMark == null ? step.title : 'Отметить: ${step.title}',
            onTap: step.onMark ?? step.onTap ?? () {},
            child: SizedBox(
              width: _side + _marker + 14,
              child: Padding(
                padding: const EdgeInsets.only(left: _side, right: 14),
                child: Column(children: [
                  SizedBox(height: 10, child: rail(!first, reached)),
                  ExcludeSemantics(child: marker),
                  Expanded(child: rail(!last, step.done)),
                ]),
              ),
            ),
          ),
        ),
        Expanded(
          child: Tap(
            label: step.detail.isEmpty ? step.title : '${step.title}, ${step.detail}',
            onTap: step.onTap ?? step.onMark ?? () {},
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 10, 16, 14),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: _marker),
                      child: Align(alignment: Alignment.centerLeft, heightFactor: 1, child: Text(step.title, style: T.subject.copyWith(color: c.text, fontWeight: current ? FontWeight.w600 : null))),
                    ),
                    if (step.detail.isNotEmpty) Text(step.detail, style: T.caption.copyWith(color: c.muted)),
                    if (step.progress != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8, right: 8),
                        child: ClipRRect(borderRadius: BorderRadius.circular(2), child: LinearProgressIndicator(value: step.progress, minHeight: 4, color: c.link, backgroundColor: c.track)),
                      ),
                  ]),
                ),
                if (step.onTap != null) ...[const SizedBox(width: 8), AppIcon('chevron', size: 16, color: c.muted)],
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class LeadMark extends StatelessWidget {
  const LeadMark(this.text, {super.key, this.note = ''});
  final String text;
  final String note;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.tint, borderRadius: rounded(10)),
      child: FittedBox(
        child: Column(children: [
          Text(text, style: T.heading.copyWith(color: c.link, height: note.isEmpty ? null : 1.1)),
          if (note.isNotEmpty) Text(note, style: T.micro.copyWith(color: c.link, fontSize: 10, height: 1.1)),
        ]),
      ),
    );
  }
}

class FlowFact extends StatelessWidget {
  const FlowFact(this.label, this.value, {super.key, this.share});
  final String label;
  final String value;
  final double? share;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _side, vertical: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LayoutBuilder(
          builder: (context, box) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(label, style: T.subject.copyWith(color: c.text))),
            const SizedBox(width: 12),
            ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth * 0.47), child: Text(value, textAlign: TextAlign.end, style: T.captionSemi.copyWith(color: c.link, height: 20 / 13))),
          ]),
        ),
        if (share != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: ClipRRect(borderRadius: BorderRadius.circular(2), child: LinearProgressIndicator(value: share, minHeight: 4, color: c.link, backgroundColor: c.track)),
          ),
      ]),
    );
  }
}

class FlowDot extends StatelessWidget {
  const FlowDot(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _side, vertical: 7),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 3), child: AppIcon('close', size: 16, color: c.danger)),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: T.subject.copyWith(color: c.text))),
      ]),
    );
  }
}

class FlowNote extends StatelessWidget {
  const FlowNote(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.fromLTRB(_side, 8, _side, 2), child: Text(text, style: T.captionSemi.copyWith(color: context.pal.muted)));
}

class FlowCheck extends StatelessWidget {
  const FlowCheck({super.key, required this.title, required this.done, required this.onTap});
  final String title;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Semantics(
      checked: done,
      child: Tap(
        label: title,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: _side, vertical: 11),
          child: Row(children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: done ? c.link : null, border: done ? null : Border.all(color: c.muted, width: 1.5)),
              child: done ? AppIcon('check', size: 16, color: c.onLink) : null,
            ),
            const SizedBox(width: 14),
            Expanded(child: Text(title, style: T.subject.copyWith(color: c.text))),
          ]),
        ),
      ),
    );
  }
}

class FlowTile {
  const FlowTile({required this.icon, required this.title, this.value = '', this.note = '', this.onTap, this.alert = false, this.picked = false});
  final String icon;
  final String title;
  final String value;
  final String note;
  final VoidCallback? onTap;
  final bool alert;
  final bool picked;
}

class FlowTiles extends StatelessWidget {
  const FlowTiles(this.tiles, {super.key, this.columns = 2});
  final List<FlowTile> tiles;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: LayoutBuilder(builder: (context, box) {
        final fit = (box.maxWidth / ((columns > 2 ? 104 : 132) * scale)).floor().clamp(1, columns);
        return Column(children: [
          for (var i = 0; i < tiles.length; i += fit)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
              child: IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var k = 0; k < fit; k++) ...[
                    if (k > 0) const SizedBox(width: 8),
                    Expanded(child: i + k < tiles.length ? _TileBox(tiles[i + k]) : const SizedBox()),
                  ],
                ]),
              ),
            ),
        ]);
      }),
    );
  }
}

class _TileBox extends StatelessWidget {
  const _TileBox(this.tile);
  final FlowTile tile;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final box = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: tile.picked ? c.tint : c.background, borderRadius: rounded(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          IconPad(tile.icon, size: 40),
          if (tile.note.isNotEmpty) Flexible(child: Padding(padding: const EdgeInsets.only(left: 6, top: 2), child: Text(tile.note, textAlign: TextAlign.end, style: T.captionSemi.copyWith(color: tile.alert ? c.danger : c.muted)))),
        ]),
        const SizedBox(height: 10),
        if (tile.title.contains(' '))
          Text(tile.title.cased, style: T.subject.copyWith(color: c.text, height: 1.2))
        else
          FittedBox(fit: BoxFit.scaleDown, child: Text(tile.title.cased, style: T.subject.copyWith(color: c.text, height: 1.2))),
        if (tile.value.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(tile.value, style: T.subject.copyWith(color: c.link, fontWeight: FontWeight.w700))),
      ]),
    );
    return tile.onTap == null ? box : Tap(label: [tile.title, if (tile.value.isNotEmpty) tile.value, if (tile.note.isNotEmpty) tile.note].join(', '), onTap: tile.onTap!, child: box);
  }
}

class FlowTrack extends StatelessWidget {
  const FlowTrack(this.steps, {super.key});
  final List<(String, String)> steps;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (i, (icon, title)) in steps.indexed)
          Expanded(
            child: Column(children: [
              Row(children: [
                Expanded(child: Container(height: 2, color: i == 0 ? Colors.transparent : c.link)),
                IconPad(icon, size: 44, radius: 22),
                Expanded(child: Container(height: 2, color: i == steps.length - 1 ? Colors.transparent : c.link)),
              ]),
              const SizedBox(height: 6),
              Text(title.cased, textAlign: TextAlign.center, style: T.captionSemi.copyWith(color: c.text)),
            ]),
          ),
      ]),
    );
  }
}

class FlowBar extends StatelessWidget {
  const FlowBar({super.key, required this.title, required this.detail, required this.value, required this.share, this.onTap});
  final String title;
  final String detail;
  final String value;
  final double share;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: Text(title.cased, style: T.subject.copyWith(color: c.text))),
          const SizedBox(width: 10),
          Text(value, style: T.heading.copyWith(color: c.link)),
        ]),
        const SizedBox(height: 6),
        ClipRRect(borderRadius: rounded(4), child: LinearProgressIndicator(value: share, minHeight: 8, color: c.link, backgroundColor: c.tint)),
        const SizedBox(height: 4),
        Text(detail.cased, style: T.caption.copyWith(color: c.muted)),
      ]),
    );
    return onTap == null ? body : Tap(label: '$title, $value, $detail', onTap: onTap!, child: body);
  }
}

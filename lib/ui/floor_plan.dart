import 'dart:io';

import 'package:flutter/material.dart';

import '../domain/campus_places.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'derived.dart';
import 'icons.dart';
import 'scope.dart';
import 'sheet.dart';
import 'theme.dart';
import 'type_settings.dart';

class FloorPlanButton extends StatelessWidget {
  const FloorPlanButton({super.key, required this.building, required this.floor});
  final String building;
  final int floor;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final key = CampusNotes.planKey(building, floor);
    final path = context.app.store.campus.value.plans[key];
    return Tap(
      label: path == null ? 'Добавить фото плана: $floor этаж' : 'План: $floor этаж',
      onTap: () => path == null ? _add(context, key) : _show(context, key, path),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          AppIcon(path == null ? 'camera' : 'campus', size: 18, color: c.link),
          const SizedBox(width: 6),
          Text('План'.cased, style: T.captionSemi.copyWith(color: c.link)),
        ]),
      ),
    );
  }

  Future<void> _add(BuildContext context, String key) async {
    final app = context.app;
    final picked = await showChoiceSheet(context, title: 'План этажа', options: const ['Сфотографировать', 'Выбрать из галереи'], selected: -1);
    if (picked == null) return;
    String? path;
    try {
      path = await app.files.photo(camera: picked == 0, keep: app.store.photoPaths);
    } catch (_) {
      if (context.mounted) showToast(context, 'Не удалось открыть ${picked == 0 ? 'камеру' : 'фото'}');
      return;
    }
    if (path != null) app.store.setCampus(app.store.campus.value.withPlan(key, path));
  }

  Future<void> _show(BuildContext context, String key, String path) => showAppSheet<void>(
        context,
        title: '${buildingName(building)}, ${floorTitle(floor).toLowerCase()}',
        tall: true,
        scrollable: false,
        builder: (ctx) => Column(children: [
          Expanded(
            child: ClipRRect(
              borderRadius: rounded(16),
              child: InteractiveViewer(maxScale: 8, child: SizedBox.expand(child: Image.file(File(path), fit: BoxFit.contain, cacheWidth: 2200, errorBuilder: (_, _, _) => Center(child: Text('Фото не найдено', style: T.body.copyWith(color: ctx.pal.muted)))))),
            ),
          ),
          const VGap(10),
          PrimaryButton(
            label: 'Удалить фото',
            secondary: true,
            onTap: () async {
              final app = ctx.app;
              if (!await confirm(ctx, title: 'Удалить фото?')) return;
              app.store.setCampus(app.store.campus.value.withPlan(key, null));
              if (ctx.mounted) Navigator.of(ctx).pop();
              await app.files.delete(path);
            },
          ),
        ]),
      );
}

class RoomCell extends StatelessWidget {
  const RoomCell({super.key, required this.room, required this.onTap, this.free = false, this.until, this.selected = false});
  final String room;
  final bool free;
  final int? until;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final icon = switch (roomGroup(room)) { RoomGroup.computer => 'computer', RoomGroup.lab => 'lab', RoomGroup.office => 'teacher', RoomGroup.study => null };
    final time = free && until != null ? 'до ${minutesToTime(until!)}' : '';
    final tone = selected ? c.onLink : (free ? c.link : c.text);
    return Tap(
      label: '$room, ${roomNote(room)}${free ? ', свободна $time'.trimRight() : ''}',
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 64),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: selected ? c.link : (free ? c.tint : c.background), borderRadius: rounded(10)),
        child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          if (icon != null) ...[AppIcon(icon, size: 14, color: selected || free ? tone : c.muted), const SizedBox(width: 5)],
          Text(room.substring(room.indexOf('.') + 1), style: T.subject.copyWith(color: tone)),
          if (time.isNotEmpty) ...[const SizedBox(width: 6), Text(time, style: T.micro.copyWith(color: tone))],
        ]),
      ),
    );
  }
}

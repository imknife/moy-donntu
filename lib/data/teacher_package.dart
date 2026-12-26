import '../domain/directory.dart';
import '../domain/models.dart';
import '../domain/planned.dart';

GroupPackage teacherPackage(String name, List<SharedLesson> lessons, GroupPackage? base, {List<PlannedEvent> planned = const []}) => GroupPackage(
      code: name,
      semesterStart: base?.semesterStart,
      bells: base?.bells,
      calendar: base?.calendar,
      lessons: [
        for (final l in lessons)
          Lesson(
            day: l.day,
            num: l.num,
            week: l.week,
            subgroup: l.subgroup,
            subject: l.subject,
            kind: l.kind,
            rooms: [for (final r in l.rooms) roomFromLabel(r)],
            teachers: [for (final t in (l.teachers.isEmpty ? [name] : l.teachers)) Teacher(rank: '', name: t)],
            stream: [for (final g in l.groups) StreamGroup(code: g, subgroup: 0)],
          ),
      ],
      overrides: const [],
      planned: planned,
      lastChange: null,
      contentHash: '$name:${lessons.length}',
      version: 1,
    );

import 'dart:convert';

import 'package:flutter_lab/data/app_controller.dart';
import 'package:flutter_lab/data/share_files.dart';
import 'package:flutter_lab/domain/year_recap.dart';

import 'support.dart';

const _discrete = 'Дискретная математика';

const yearSample = YearRecap(year: 2026, from: '2026-09-01', pairs: 268, minutes: 25460, days: 82, weekdays: [50, 48, 52, 41, 47, 30, 0], busiest: '2026-10-14', busiestPairs: 5, walked: 18400, subjects: [(name: _discrete, count: 48)], tickets: 34, deadlines: 9, studied: 400, badges: ['note-1', 'topic-10'], early: 45, room: (name: '11.243', count: 34), teacher: (name: 'Рычка О.В.', count: 40));

Map<String, Object> yearStored({String theme = 'light'}) => {
      'preferences': jsonEncode({'theme': theme, 'onboarded': true}),
      'deadlines': jsonEncode([for (var i = 0; i < 9; i++) {'id': 'x$i', 'title': 'Сдано $i', 'due': '2026-12-0${i + 1}', 'createdAt': '', 'done': true}]),
      'exam-topics': jsonEncode([for (var i = 0; i < 34; i++) {'id': 't$i', 'subject': _discrete, 'title': 'Билет $i', 'done': true}]),
      'exam-results': jsonEncode([
        for (final (i, mark) in [5, 4, 5, 4].indexed) {'subject': 'Предмет $i', 'kind': 'exam', 'mark': mark, 'date': '2026-06-1$i'},
        for (var i = 0; i < 3; i++) {'subject': 'Зачёт $i', 'kind': 'credit', 'mark': 1, 'date': '2026-06-0${i + 1}'},
      ]),
      'study-log': jsonEncode([{'date': '2026-12-20', 'subject': _discrete, 'minutes': 385}]),
      'visits': jsonEncode({'last': '2026-12-26', 'streak': 9, 'best': 31, 'total': 74}),
      'season': jsonEncode({'last': '2026-12-28', 'items': ['antlers', 'tangerine', 'ball', 'gingerbread', 'fir'], 'opened': {'newYear': 6}, 'pats': 12}),
    };

Future<AppController> yearController({String theme = 'light', DateTime? now, Map<String, Object>? stored, Sharing sharing = const PlatformSharing()}) =>
    makeController(group: 'ПИ-25а', subgroup: 1, now: now ?? DateTime.utc(2026, 12, 28, 8), stored: stored ?? yearStored(theme: theme), sharing: sharing);

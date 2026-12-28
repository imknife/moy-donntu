import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/attendance.dart';
import '../domain/badges.dart';
import '../domain/deadline.dart';
import '../domain/exam_kit.dart';
import '../domain/exam_topics.dart';
import '../domain/admission.dart';
import '../domain/campus_places.dart';
import '../domain/journal.dart';
import '../domain/notes.dart';
import '../domain/planned.dart';
import '../domain/reminder.dart';
import '../domain/saved.dart';
import '../domain/season.dart';
import '../domain/session_result.dart';
import '../domain/study_log.dart';
import '../domain/subject_card.dart';
import '../domain/time_utils.dart';
import '../domain/year_recap.dart';
import 'material_files.dart';

enum ThemeChoice { system, light, dark }

const defaultQuickServices = ['attendance', 'gradebook', 'rooms', 'teachers'];

@immutable
class Prefs {
  const Prefs({
    this.theme = ThemeChoice.system,
    this.mode = 0,
    this.hidePast = false,
    this.showCancelled = true,
    this.onboarded = false,
    this.startScreen = 'schedule',
    this.autoSync = true,
    this.largeText = false,
    this.savedTeachers = const [],
    this.savedGroups = const [],
    this.evening = false,
    this.activeTeacher = '',
    this.lastTeacher = '',
    this.quickServices = defaultQuickServices,
    this.displayName = '',
    this.lockscreen = true,
    this.persistent = false,
    this.autostartDone = false,
    this.reminders = false,
    this.changeAlerts = true,
    this.notificationMinutes = 15,
    this.hiddenKinds = const [],
    this.showGaps = true,
    this.readNotices = const [],
    this.accent = 0,
    this.accent2 = 0,
    this.kindColors = const {},
    this.iconTone = 'accent',
    this.iconColor = 0,
    this.daySolid = false,
    this.betaCode = '',
    this.betaOn = false,
    this.savedRooms = const [],
    this.savedOrder = const [],
    this.savedLabels = const {},
    this.glassMenu = true,
    this.examAlerts = false,
    this.markAlerts = false,
    this.markButtons = true,
    this.dayFeed = false,
    this.ticketAlerts = false,
    this.gradeAlerts = true,
    this.seasonal = true,
    this.pet = true,
  });
  final ThemeChoice theme;
  final int mode;
  final bool hidePast;
  final bool showCancelled;
  final bool onboarded;
  final String startScreen;
  final bool autoSync;
  final bool largeText;
  final List<String> savedTeachers;
  final List<String> savedGroups;
  final bool evening;
  final String activeTeacher;
  final String lastTeacher;
  final List<String> quickServices;
  final String displayName;
  final bool lockscreen;
  final bool persistent;
  final bool autostartDone;
  final bool reminders;
  final bool changeAlerts;
  final int notificationMinutes;
  final List<String> hiddenKinds;
  final bool showGaps;
  final List<String> readNotices;
  final int accent;
  final int accent2;
  final Map<String, int> kindColors;
  final String iconTone;
  final int iconColor;
  final bool daySolid;
  final String betaCode;
  final bool betaOn;
  final List<String> savedRooms;
  final List<String> savedOrder;
  final Map<String, String> savedLabels;
  final bool glassMenu;
  final bool examAlerts;
  final bool markAlerts;
  final bool markButtons;
  final bool dayFeed;
  final bool ticketAlerts;
  final bool gradeAlerts;
  final bool seasonal;
  final bool pet;

  List<SavedRef> get saved => orderedSaved(groups: savedGroups, teachers: savedTeachers, rooms: savedRooms, order: savedOrder);

  Prefs copyWith({
    ThemeChoice? theme,
    int? mode,
    bool? hidePast,
    bool? showCancelled,
    bool? onboarded,
    String? startScreen,
    bool? autoSync,
    bool? largeText,
    List<String>? savedTeachers,
    List<String>? savedGroups,
    bool? evening,
    String? activeTeacher,
    String? lastTeacher,
    List<String>? quickServices,
    String? displayName,
    bool? lockscreen,
    bool? persistent,
    bool? autostartDone,
    bool? reminders,
    bool? changeAlerts,
    int? notificationMinutes,
    List<String>? hiddenKinds,
    bool? showGaps,
    List<String>? readNotices,
    int? accent,
    int? accent2,
    Map<String, int>? kindColors,
    String? iconTone,
    int? iconColor,
    bool? daySolid,
    String? betaCode,
    bool? betaOn,
    List<String>? savedRooms,
    List<String>? savedOrder,
    Map<String, String>? savedLabels,
    bool? glassMenu,
    bool? examAlerts,
    bool? markAlerts,
    bool? markButtons,
    bool? dayFeed,
    bool? ticketAlerts,
    bool? gradeAlerts,
    bool? seasonal,
    bool? pet,
  }) =>
      Prefs(
        daySolid: daySolid ?? this.daySolid,
        betaCode: betaCode ?? this.betaCode,
        betaOn: betaOn ?? this.betaOn,
        savedRooms: savedRooms ?? this.savedRooms,
        savedOrder: savedOrder ?? this.savedOrder,
        savedLabels: savedLabels ?? this.savedLabels,
        glassMenu: glassMenu ?? this.glassMenu,
        examAlerts: examAlerts ?? this.examAlerts,
        markAlerts: markAlerts ?? this.markAlerts,
        markButtons: markButtons ?? this.markButtons,
        dayFeed: dayFeed ?? this.dayFeed,
        ticketAlerts: ticketAlerts ?? this.ticketAlerts,
        gradeAlerts: gradeAlerts ?? this.gradeAlerts,
        seasonal: seasonal ?? this.seasonal,
        pet: pet ?? this.pet,
        accent: accent ?? this.accent,
        accent2: accent2 ?? this.accent2,
        kindColors: kindColors ?? this.kindColors,
        iconTone: iconTone ?? this.iconTone,
        iconColor: iconColor ?? this.iconColor,
        theme: theme ?? this.theme,
        mode: mode ?? this.mode,
        hidePast: hidePast ?? this.hidePast,
        showCancelled: showCancelled ?? this.showCancelled,
        onboarded: onboarded ?? this.onboarded,
        startScreen: startScreen ?? this.startScreen,
        autoSync: autoSync ?? this.autoSync,
        largeText: largeText ?? this.largeText,
        savedTeachers: savedTeachers ?? this.savedTeachers,
        savedGroups: savedGroups ?? this.savedGroups,
        evening: evening ?? this.evening,
        activeTeacher: activeTeacher ?? this.activeTeacher,
        lastTeacher: lastTeacher ?? this.lastTeacher,
        quickServices: quickServices ?? this.quickServices,
        displayName: displayName ?? this.displayName,
        lockscreen: lockscreen ?? this.lockscreen,
        persistent: persistent ?? this.persistent,
        autostartDone: autostartDone ?? this.autostartDone,
        reminders: reminders ?? this.reminders,
        changeAlerts: changeAlerts ?? this.changeAlerts,
        notificationMinutes: notificationMinutes ?? this.notificationMinutes,
        hiddenKinds: hiddenKinds ?? this.hiddenKinds,
        showGaps: showGaps ?? this.showGaps,
        readNotices: readNotices ?? this.readNotices,
      );

  Map<String, dynamic> toJson() => {
        'theme': theme.name,
        'mode': mode,
        'hidePast': hidePast,
        'showCancelled': showCancelled,
        'onboarded': onboarded,
        'startScreen': startScreen,
        'autoSync': autoSync,
        'fontSize': largeText ? 'large' : 'normal',
        'savedTeachers': savedTeachers,
        'savedGroups': savedGroups,
        'evening': evening,
        'activeTeacher': activeTeacher,
        'lastTeacher': lastTeacher,
        'quickServices': quickServices,
        'lockscreen': lockscreen,
        'persistent': persistent,
        'autostartDone': autostartDone,
        'reminders': reminders,
        'changeAlerts': changeAlerts,
        'notificationMinutes': notificationMinutes,
        'hiddenKinds': hiddenKinds,
        'showGaps': showGaps,
        'readNotices': readNotices,
        'accent': accent,
        'accent2': accent2,
        'kindColors': kindColors,
        'iconTone': iconTone,
        'iconColor': iconColor,
        'daySolid': daySolid,
        'betaCode': betaCode,
        'betaOn': betaOn,
        'savedRooms': savedRooms,
        'savedOrder': savedOrder,
        'savedLabels': savedLabels,
        'glassMenu': glassMenu,
        'examAlerts': examAlerts,
        'markAlerts': markAlerts,
        'markButtons': markButtons,
        'dayFeed': dayFeed,
        'ticketAlerts': ticketAlerts,
        'gradeAlerts': gradeAlerts,
        'seasonal': seasonal,
        'pet': pet,
      };

  factory Prefs.fromJson(Map<String, dynamic> j) => Prefs(
        theme: ThemeChoice.values.firstWhere((t) => t.name == j['theme'], orElse: () => ThemeChoice.system),
        mode: (j['mode'] as int?)?.clamp(0, 2) ?? 0,
        hidePast: j['hidePast'] as bool? ?? false,
        showCancelled: j['showCancelled'] as bool? ?? true,
        onboarded: j['onboarded'] as bool? ?? false,
        startScreen: j['startScreen'] as String? ?? 'schedule',
        autoSync: j['autoSync'] as bool? ?? true,
        largeText: j['fontSize'] == 'large',
        savedTeachers: [for (final s in (j['savedTeachers'] as List? ?? const [])) s as String],
        savedGroups: [for (final s in (j['savedGroups'] as List? ?? const [])) s as String],
        evening: j['evening'] as bool? ?? false,
        activeTeacher: j['activeTeacher'] as String? ?? '',
        lastTeacher: j['lastTeacher'] as String? ?? '',
        quickServices: [for (final s in (j['quickServices'] as List? ?? defaultQuickServices)) s as String],
        lockscreen: j['lockscreen'] as bool? ?? true,
        persistent: j['persistent'] as bool? ?? false,
        autostartDone: j['autostartDone'] as bool? ?? false,
        reminders: j['reminders'] as bool? ?? false,
        changeAlerts: j['changeAlerts'] as bool? ?? true,
        notificationMinutes: (j['notificationMinutes'] as num?)?.toInt() ?? 15,
        hiddenKinds: [for (final s in (j['hiddenKinds'] as List? ?? const [])) s as String],
        showGaps: j['showGaps'] as bool? ?? true,
        readNotices: [for (final s in (j['readNotices'] as List? ?? const [])) s as String],
        accent: (j['accent'] as num?)?.toInt() ?? 0,
        accent2: (j['accent2'] as num?)?.toInt() ?? 0,
        kindColors: {for (final e in ((j['kindColors'] as Map?) ?? const {}).entries) e.key as String: (e.value as num).toInt()},
        iconTone: j['iconTone'] as String? ?? 'accent',
        iconColor: (j['iconColor'] as num?)?.toInt() ?? 0,
        daySolid: j['daySolid'] as bool? ?? false,
        betaCode: j['betaCode'] as String? ?? '',
        betaOn: j['betaOn'] as bool? ?? false,
        savedRooms: [for (final s in (j['savedRooms'] as List? ?? const [])) s as String],
        savedOrder: [for (final s in (j['savedOrder'] as List? ?? const [])) s as String],
        savedLabels: {for (final e in ((j['savedLabels'] as Map?) ?? const {}).entries) e.key as String: e.value as String},
        glassMenu: j['glassMenu'] as bool? ?? true,
        examAlerts: j['examAlerts'] as bool? ?? false,
        markAlerts: j['markAlerts'] as bool? ?? false,
        markButtons: j['markButtons'] as bool? ?? true,
        dayFeed: j['dayFeed'] as bool? ?? false,
        ticketAlerts: j['ticketAlerts'] as bool? ?? false,
        gradeAlerts: j['gradeAlerts'] as bool? ?? true,
        seasonal: j['seasonal'] as bool? ?? true,
        pet: j['pet'] as bool? ?? true,
      );

  @override
  bool operator ==(Object other) => other is Prefs && other.displayName == displayName && jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => Object.hash(jsonEncode(toJson()), displayName);
}

typedef Selection = ({String group, int subgroup});

class RecentSearch {
  const RecentSearch(this.title, this.page, this.params);
  final String title;
  final String page;
  final Map<String, String> params;

  Map<String, dynamic> toJson() => {'title': title, 'page': page, 'params': params};

  factory RecentSearch.fromJson(Map<String, dynamic> j) =>
      RecentSearch(j['title'] as String, j['page'] as String, (j['params'] as Map? ?? const {}).cast<String, String>());
}

class AppStore {
  AppStore._(this._sp, Selection selection, Prefs prefs)
      : selection = ValueNotifier(selection),
        prefs = ValueNotifier(prefs),
        deadlines = ValueNotifier(_list(_sp, 'deadlines', Deadline.fromJson)),
        materials = ValueNotifier(_list(_sp, 'materials', MaterialFile.fromJson)),
        notes = ValueNotifier(_list(_sp, 'notes', Note.fromJson)),
        recents = ValueNotifier(_list(_sp, 'recent-searches', RecentSearch.fromJson)),
        own = ValueNotifier(_list(_sp, 'own-lessons', PlannedEvent.fromJson)),
        topics = ValueNotifier(_list(_sp, 'exam-topics', ExamTopic.fromJson)),
        marks = ValueNotifier(_list(_sp, 'absences', LessonMark.fromJson)),
        results = ValueNotifier(_list(_sp, 'exam-results', ExamResult.fromJson)),
        subjects = ValueNotifier(_cards(_sp)),
        journal = ValueNotifier(_journal(_sp)),
        applicant = ValueNotifier(_applicant(_sp)),
        campus = ValueNotifier(_campus(_sp)),
        reminders = ValueNotifier(_list(_sp, 'reminders', SetReminder.fromJson)),
        study = ValueNotifier(_list(_sp, 'study-log', StudyEntry.fromJson)),
        asked = ValueNotifier(_list(_sp, 'asked', AskedQuestion.fromJson)),
        focus = ValueNotifier(FocusRun.parse(_read(_sp, 'focus'))),
        kit = ValueNotifier(_kit(_sp)),
        season = ValueNotifier(SeasonLog.fromJson(_read(_sp, 'season') ?? const {})),
        years = ValueNotifier(YearBook.fromJson(_read(_sp, 'year-recap') ?? const {})),
        visits = ValueNotifier(Visits.fromJson(_read(_sp, 'visits') ?? const {}));

  final SharedPreferences _sp;
  final ValueNotifier<Selection> selection;
  final ValueNotifier<Prefs> prefs;
  final ValueNotifier<List<Note>> notes;
  final ValueNotifier<List<Deadline>> deadlines;
  final ValueNotifier<List<RecentSearch>> recents;
  final ValueNotifier<List<MaterialFile>> materials;
  final ValueNotifier<List<PlannedEvent>> own;
  final ValueNotifier<List<ExamTopic>> topics;
  final ValueNotifier<List<LessonMark>> marks;
  final ValueNotifier<List<ExamResult>> results;
  final ValueNotifier<SubjectCards> subjects;
  final ValueNotifier<List<SetReminder>> reminders;
  final ValueNotifier<Visits> visits;
  final ValueNotifier<SeasonLog> season;
  final ValueNotifier<YearBook> years;
  final ValueNotifier<List<StudyEntry>> study;
  final ValueNotifier<List<AskedQuestion>> asked;
  final ValueNotifier<FocusRun?> focus;
  final ValueNotifier<ExamKit> kit;
  final ValueNotifier<Journal> journal;
  final ValueNotifier<Applicant> applicant;
  final ValueNotifier<CampusNotes> campus;

  static const backupKeys = ['selection', 'preferences', 'name', 'notes', 'deadlines', 'recent-searches', 'own-lessons', 'exam-topics', 'absences', 'exam-results', 'subjects', 'visits', 'study-log', 'asked', 'exam-kit', 'season', 'year-recap', 'journal', 'applicant', 'campus'];

  static List<E> _list<E>(SharedPreferences sp, String key, E Function(Map<String, dynamic>) parse) {
    final raw = sp.getString(key);
    if (raw == null) return [];
    try {
      return [for (final item in jsonDecode(raw) as List) parse(item as Map<String, dynamic>)];
    } catch (_) {
      return [];
    }
  }

  static Journal _journal(SharedPreferences sp) {
    try {
      return Journal.fromJson(_read(sp, 'journal') ?? const {});
    } catch (_) {
      return Journal.empty;
    }
  }

  static CampusNotes _campus(SharedPreferences sp) {
    try {
      return CampusNotes.fromJson(_read(sp, 'campus') ?? const {});
    } catch (_) {
      return const CampusNotes();
    }
  }

  static Applicant _applicant(SharedPreferences sp) {
    try {
      return Applicant.fromJson(_read(sp, 'applicant') ?? const {});
    } catch (_) {
      return const Applicant();
    }
  }

  static ExamKit _kit(SharedPreferences sp) {
    try {
      return ExamKit.fromJson(_read(sp, 'exam-kit') ?? const {});
    } catch (_) {
      return const ExamKit();
    }
  }

  static SubjectCards _cards(SharedPreferences sp) {
    try {
      return {for (final e in (_read(sp, 'subjects') ?? const <String, dynamic>{}).entries) e.key: SubjectCard.fromJson(e.value as Map<String, dynamic>)};
    } catch (_) {
      return const {};
    }
  }

  static Future<AppStore> open() async => fromPreferences(await SharedPreferences.getInstance());

  static AppStore fromPreferences(SharedPreferences sp) {
    final sel = _read(sp, 'selection');
    final prefs = _read(sp, 'preferences');
    final group = sel?['group'] as String? ?? '';
    final name = sp.getString('name') ?? '';
    final base = (prefs == null ? const Prefs() : Prefs.fromJson(prefs)).copyWith(displayName: name);
    final onboarded = prefs?['onboarded'] as bool? ?? group.isNotEmpty;
    return AppStore._(sp, (group: group, subgroup: ((sel?['subgroup'] as int?) ?? 0).clamp(0, 2)), base.copyWith(onboarded: onboarded));
  }

  static Map<String, dynamic>? _read(SharedPreferences sp, String key) {
    final raw = sp.getString(key);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  void setGroup(String group, [int? subgroup]) {
    selection.value = (group: group, subgroup: subgroup ?? selection.value.subgroup);
    _sp.setString('selection', jsonEncode({'group': selection.value.group, 'subgroup': selection.value.subgroup}));
  }

  void setSubgroup(int subgroup) => setGroup(selection.value.group, subgroup);

  void setPrefs(Prefs Function(Prefs) change) {
    final before = prefs.value;
    prefs.value = change(before);
    _sp.setString('preferences', jsonEncode(prefs.value.toJson()));
    if (prefs.value.displayName != before.displayName) _sp.setString('name', prefs.value.displayName);
  }

  void saveNote(Note note) {
    notes.value = [note, ...notes.value.where((n) => n.id != note.id)];
    _persistNotes();
  }

  void removeNote(String id) {
    notes.value = notes.value.where((n) => n.id != id).toList();
    _persistNotes();
  }

  void removeNotes(Set<String> ids) {
    notes.value = notes.value.where((n) => !ids.contains(n.id)).toList();
    _persistNotes();
  }

  void _persistNotes() => _sp.setString('notes', jsonEncode([for (final n in notes.value) n.toJson()]));

  void saveDeadline(Deadline item) {
    final index = deadlines.value.indexWhere((d) => d.id == item.id);
    deadlines.value = index < 0 ? [...deadlines.value, item] : [for (final d in deadlines.value) d.id == item.id ? item : d];
    _persistDeadlines();
  }

  void removeDeadline(String id) {
    deadlines.value = deadlines.value.where((d) => d.id != id).toList();
    _persistDeadlines();
  }

  void removeDeadlines(Set<String> ids) {
    deadlines.value = deadlines.value.where((d) => !ids.contains(d.id)).toList();
    _persistDeadlines();
  }

  void _persistDeadlines() => _sp.setString('deadlines', jsonEncode([for (final d in deadlines.value) d.toJson()]));

  void addMaterial(MaterialFile file) {
    materials.value = [...materials.value, file];
    _persistMaterials();
  }

  void removeMaterial(String id) {
    materials.value = materials.value.where((m) => m.id != id).toList();
    _persistMaterials();
  }

  void _persistMaterials() => _sp.setString('materials', jsonEncode([for (final m in materials.value) m.toJson()]));

  void addRecent(RecentSearch entry) {
    recents.value = [entry, ...recents.value.where((r) => r.title != entry.title)].take(6).toList();
    _sp.setString('recent-searches', jsonEncode([for (final r in recents.value) r.toJson()]));
  }

  void saveOwn(PlannedEvent item) {
    own.value = [for (final e in own.value) if (e.id != item.id) e, item]..sort(plannedOrder);
    _persistOwn();
  }

  void removeOwn(String id) {
    own.value = [for (final e in own.value) if (e.id != id) e];
    _persistOwn();
  }

  void _persistOwn() => _sp.setString('own-lessons', jsonEncode([for (final e in own.value) e.toJson()]));

  void setTopics(List<ExamTopic> next) {
    topics.value = next;
    _sp.setString('exam-topics', jsonEncode([for (final t in next) t.toJson()]));
  }

  LessonMark? markOf(DateTime date, String key) {
    final id = '${ymd(date)}|$key';
    for (final m in marks.value) {
      if (m.id == id) return m;
    }
    return null;
  }

  void setMarks(List<LessonMark> items) {
    final ids = {for (final m in items) m.id};
    _saveMarks([for (final m in marks.value) if (!ids.contains(m.id)) m, ...items]);
  }

  void removeMarks(Set<String> ids) => _saveMarks([for (final m in marks.value) if (!ids.contains(m.id)) m]);

  void _saveMarks(List<LessonMark> next) {
    marks.value = next;
    _sp.setString('absences', jsonEncode([for (final m in next) m.toJson()]));
  }

  void setResult(ExamResult item, {bool clear = false}) {
    results.value = [for (final r in results.value) if (r.id != item.id) r, if (!clear) item];
    _sp.setString('exam-results', jsonEncode([for (final r in results.value) r.toJson()]));
  }

  void setOfficial(List<ExamResult> next) {
    final known = {for (final r in results.value) if (r.official) r.id: '${r.mark}|${r.date}'};
    final fresh = {for (final r in next) r.id: '${r.mark}|${r.date}'};
    if (mapEquals(known, fresh)) return;
    results.value = [for (final r in results.value) if (!r.official && !fresh.containsKey(r.id)) r, ...next];
    _sp.setString('exam-results', jsonEncode([for (final r in results.value) r.toJson()]));
  }

  void setSubject(String subject, SubjectCard Function(SubjectCard card) change) {
    final next = change(cardOf(subjects.value, subject));
    subjects.value = {for (final e in subjects.value.entries) if (e.key != subject) e.key: e.value, if (!next.isEmpty) subject: next};
    _sp.setString('subjects', jsonEncode({for (final e in subjects.value.entries) e.key: e.value.toJson()}));
  }

  void saveReminder(SetReminder item) => _setReminders([for (final r in reminders.value) if (r.id != item.id) r, item]);

  void removeReminder(int id) => _setReminders([for (final r in reminders.value) if (r.id != id) r]);

  void dropPastReminders(int nowMillis) {
    if (reminders.value.any((r) => r.at <= nowMillis)) _setReminders([for (final r in reminders.value) if (r.at > nowMillis) r]);
  }

  void _setReminders(List<SetReminder> next) {
    reminders.value = next..sort((a, b) => a.at - b.at);
    _sp.setString('reminders', jsonEncode([for (final r in next) r.toJson()]));
  }

  void visit(DateTime today) {
    final next = visits.value.on(today);
    if (identical(next, visits.value)) return;
    visits.value = next;
    _sp.setString('visits', jsonEncode(next.toJson()));
  }

  void setAsked(List<AskedQuestion> next) {
    asked.value = next;
    _sp.setString('asked', jsonEncode([for (final a in next) a.toJson()]));
  }

  void addAsked(String subject, String text, DateTime day) {
    if (text.trim().isNotEmpty) setAsked([...asked.value, AskedQuestion(id: 'a${DateTime.now().microsecondsSinceEpoch}', subject: subject, date: ymd(day), text: text.trim())]);
  }

  void setKit(ExamKit next) {
    kit.value = next;
    _sp.setString('exam-kit', jsonEncode(next.toJson()));
  }

  void setJournal(Journal Function(Journal journal) change) {
    final next = change(journal.value);
    if (identical(next, journal.value)) return;
    journal.value = next;
    _sp.setString('journal', jsonEncode(next.toJson()));
  }

  void setCampus(CampusNotes next) {
    campus.value = next;
    _sp.setString('campus', jsonEncode(next.toJson()));
  }

  Set<String> get photoPaths => {for (final log in journal.value.classes.values) ...log.photos, ...campus.value.plans.values};

  void setApplicant(Applicant next) {
    applicant.value = next;
    _sp.setString('applicant', jsonEncode(next.toJson()));
  }

  void setClass(String subject, String group, ClassLog Function(ClassLog log) change) => setJournal((j) => j.withClass(change(j.of(subject, group))));

  void startFocus(FocusRun run) {
    focus.value = run;
    _sp.setString('focus', jsonEncode(run.toJson()));
  }

  int stopFocus(int nowMillis) {
    final run = focus.value;
    if (run == null) return 0;
    focus.value = null;
    _sp.remove('focus');
    final minutes = run.minutesBy(nowMillis);
    if (minutes > 0) {
      study.value = logStudy(study.value, toMsk(DateTime.fromMillisecondsSinceEpoch(run.start, isUtc: true)), run.subject, minutes);
      _sp.setString('study-log', jsonEncode([for (final e in study.value) e.toJson()]));
    }
    return minutes;
  }

  void setSeason(SeasonLog Function(SeasonLog log) change) {
    final next = change(season.value);
    if (identical(next, season.value)) return;
    season.value = next;
    _sp.setString('season', jsonEncode(next.toJson()));
  }

  void setYears(YearBook next) {
    years.value = next;
    _sp.setString('year-recap', jsonEncode(next.toJson()));
  }

  Map<String, String> exportAll() => {for (final key in backupKeys) if (_sp.getString(key) != null) key: _sp.getString(key)!};

  Future<void> importAll(Map<String, String> data) async {
    for (final key in backupKeys) {
      final value = data[key];
      if (value != null) {
        await _sp.setString(key, value);
      } else if (key != 'selection' && key != 'preferences') {
        await _sp.remove(key);
      }
    }
    final fresh = AppStore.fromPreferences(_sp);
    prefs.value = fresh.prefs.value;
    selection.value = fresh.selection.value;
    deadlines.value = fresh.deadlines.value;
    notes.value = fresh.notes.value;
    recents.value = fresh.recents.value;
    own.value = fresh.own.value;
    topics.value = fresh.topics.value;
    marks.value = fresh.marks.value;
    results.value = fresh.results.value;
    subjects.value = fresh.subjects.value;
    visits.value = fresh.visits.value;
    study.value = fresh.study.value;
    asked.value = fresh.asked.value;
    kit.value = fresh.kit.value;
    season.value = fresh.season.value;
    years.value = fresh.years.value;
    journal.value = fresh.journal.value;
    applicant.value = fresh.applicant.value;
    campus.value = fresh.campus.value;
  }
}

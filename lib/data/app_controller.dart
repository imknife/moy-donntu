import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../domain/brand.dart';
import '../domain/directory.dart';
import '../domain/models.dart';
import '../domain/official.dart';
import '../domain/planned.dart';
import '../domain/study_plan.dart';
import '../domain/subject_card.dart';
import 'ace_client.dart';
import 'api.dart';
import 'auth.dart';
import 'config.dart';
import 'feed.dart';
import 'loader.dart';
import 'material_files.dart';
import 'records.dart';
import 'resources.dart';
import 'native_bridge.dart';
import 'news.dart';
import 'schedule_model.dart';
import 'secret_store.dart';
import 'share_files.dart';
import 'seed_store.dart';
import 'session_items.dart';
import 'specs.dart';
import 'store.dart';
import 'teacher_package.dart';
import 'updater.dart';

Features withFeatureOverrides(Features served) {
  var f = served;
  for (final name in AppConfig.featureOverride) {
    f = switch (name) {
      'campus' => f.copyWith(campus: true),
      'knowledge' => f.copyWith(knowledge: true),
      'community' => f.copyWith(community: true),
      'friends' => f.copyWith(friends: true),
      _ => f,
    };
  }
  return f;
}

typedef PlanData = ({PlanBook book, SubjectTeachers teachers});

class AppController {
  AppController({
    required this.store,
    required this.bytes,
    this.feed,
    required List<GroupInfo> groups,
    LoadedGroup? loaded,
    MskClock? clock,
    Records? records,
    ApiClient? api,
    SecretStore? secrets,
    AceClient? ace,
    MaterialFiles? files,
    NativeBridge? native,
    NewsService? news,
    this.sharing = const PlatformSharing(),
  })  : native = native ?? const NoNativeBridge(),
        model = ValueNotifier(null),
        groups = ValueNotifier(groups),
        clock = clock ?? MskClock(),
        files = files ?? PlatformMaterialFiles() {
    final secretStore = secrets ?? MemorySecretStore();
    final recordStore = records ?? MemoryRecords();
    final apiClient = api ?? ApiClient(null);
    hub = ResourceHub(api: apiClient, records: recordStore, seed: SeedStore(bytes));
    this.news = news ?? NewsService(recordStore, clock: () => this.clock.now().millisecondsSinceEpoch);
    updates = UpdateService(native: this.native, prefs: store.prefs, apiUrl: apiClient.baseUrl);
    auth = AuthService(
      ace: ace ?? AceClient(baseUrl: AppConfig.aceUrl, secrets: secretStore, records: recordStore),
      secrets: secretStore,
      records: recordStore,
      session: session,
    );
    names.addAll((jsonDecode(utf8.decode(bytes.teachers)) as Map<String, dynamic>).cast<String, String>());
    if (loaded != null) {
      _loaded = loaded;
      names.addAll(loaded.names);
      model.value = _makeModel();
    }
    store.own.addListener(_onOwn);
    store.subjects.addListener(_onSubjects);
    store.prefs.addListener(_syncTeacher);
    model.addListener(_onTeacher);
    auth.book.addListener(_onBook);
    model.addListener(_onBook);
    session.addListener(_onSession);
    store.prefs.addListener(_onSession);
    _syncTeacher();
  }

  static const _cabinetPause = 10 * 60000;
  int _cabinetAt = 0;
  String _gradeKey = '';
  bool _restored = false;

  Future<void> syncCabinet({bool force = false}) async {
    if (session.value == null) return;
    final now = clock.now().millisecondsSinceEpoch;
    if (!force && now - _cabinetAt < _cabinetPause && now >= _cabinetAt) return;
    _cabinetAt = now;
    await Future.wait([auth.feed.refresh(), auth.book.refresh(), auth.passes.refresh()]);
  }

  void _onBook() {
    final zach = auth.book.value.data;
    final own = model.value;
    if (session.value == null || zach == null || own == null) return;
    store.setOfficial(officialResults(zach, [
      for (final x in sessionItems(own))
        if (x.lesson.lesson.kind != 'consultation') (subject: x.lesson.lesson.subject, kind: x.lesson.lesson.kind),
    ]));
    unawaited(_watchGrades());
  }

  void _onSession() {
    if (!_restored) return;
    if (session.value == null) store.setOfficial(const []);
    unawaited(_watchGrades());
  }

  Future<void> _watchGrades() async {
    if (!native.available) return;
    final zach = auth.book.value.data;
    final url = auth.ace.bookUrl;
    if (session.value == null || !store.prefs.value.gradeAlerts) {
      if (_gradeKey == '-') return;
      _gradeKey = '-';
      await native.watchAce('');
      return;
    }
    if (zach == null || url == null) return;
    final marks = currentMarks(zach);
    final key = '${session.value}|${jsonEncode(marks)}';
    if (key == _gradeKey) return;
    final token = await auth.ace.token();
    if (token == null || session.value == null || key == _gradeKey) return;
    _gradeKey = key;
    await native.watchAce(jsonEncode({'url': url, 'token': token, 'marks': marks}));
  }

  ScheduleModel teacherModelOf(String name, List<SharedLesson> lessons) {
    return ScheduleModel(pkg: teacherPackage(name, lessons, model.value?.pkg, planned: book.forTeacher(name)), subgroup: 0, names: names, nowInstant: clock.now());
  }

  void _onOwn() {
    if (_loaded != null) model.value = _makeModel();
  }

  Set<String> _hidden = const {};

  void _onSubjects() {
    if (setEquals(_hidden, hiddenSubjects(store.subjects.value))) return;
    if (_loaded != null) model.value = _makeModel();
  }

  GroupPackage decorate(GroupPackage pkg) {
    if (pkg.code != store.selection.value.group) return book.apply(pkg);
    final hidden = hiddenSubjects(store.subjects.value);
    _hidden = hidden;
    final visible = hidden.isEmpty
        ? pkg
        : pkg.copyWith(
            lessons: [for (final l in pkg.lessons) if (!hidden.contains(l.subject)) l],
            overrides: [for (final o in pkg.overrides) if (!hidden.contains(o.lesson?.subject)) o],
          );
    return book.apply(visible, own: store.own.value);
  }

  ScheduleModel modelOf(GroupPackage pkg, {int subgroup = 0}) => ScheduleModel(pkg: decorate(pkg), subgroup: subgroup, names: names, nowInstant: clock.now());

  void _syncTeacher() {
    final name = store.prefs.value.activeTeacher;
    if (name == _teacherName) return;
    _teacherResource?.removeListener(_onTeacher);
    _teacherName = name;
    _teacherSignature = 0;
    teacherModel.value = null;
    if (name.isEmpty) {
      _teacherResource = null;
      return;
    }
    _teacherResource = hub.watch(teacherScheduleSpec(name))..addListener(_onTeacher);
    _onTeacher();
  }

  void _onTeacher() {
    final lessons = _teacherResource?.value.data;
    if (lessons == null || _teacherName.isEmpty) return;
    final base = model.value?.pkg;
    final signature = Object.hash(base?.semesterStart, base?.calendar?.holidays.length, Object.hashAll([for (final l in lessons) Object.hash(l.day, l.num, l.week, l.subgroup, l.subject, l.kind, Object.hashAll(l.rooms), Object.hashAll(l.groups))]));
    if (signature == _teacherSignature && teacherModel.value != null) return;
    _teacherSignature = signature;
    teacherModel.value = teacherModelOf(_teacherName, lessons);
  }

  final AppStore store;
  SeedBytes bytes;
  final DataFeed? feed;
  late SessionBook book = bytes.sessionBook;
  final ValueNotifier<int> dataVersion = ValueNotifier(0);
  Future<bool>? _feeding;
  final ValueNotifier<List<GroupInfo>> groups;
  final ValueNotifier<ScheduleModel?> model;
  final ValueNotifier<ScheduleModel?> teacherModel = ValueNotifier(null);
  final MskClock clock;
  final MaterialFiles files;
  final NativeBridge native;
  final Sharing sharing;
  late final ResourceHub hub;
  late final NewsService news;
  late final AuthService auth;
  late final UpdateService updates;
  final Map<String, String> names = {};
  final ValueNotifier<Features> features = ValueNotifier(withFeatureOverrides(const Features()));
  final ValueNotifier<BrandPreset> brand = ValueNotifier(brandFor(null));
  final ValueNotifier<int> tab = ValueNotifier(1);
  final ValueNotifier<DateTime?> selectedDay = ValueNotifier(null);
  final ValueNotifier<String?> session = ValueNotifier(null);
  LoadedGroup? _loaded;
  Timer? _timer;
  Resource<GroupPackage>? _watched;
  Resource<List<SharedLesson>>? _teacherResource;
  String _teacherName = '';
  int _teacherSignature = 0;

  ScheduleModel _makeModel() => modelOf(_loaded!.pkg, subgroup: store.selection.value.subgroup);

  void startClock() {
    _timer?.cancel();
    final ms = 60000 - (DateTime.now().millisecondsSinceEpoch % 60000);
    _timer = Timer(Duration(milliseconds: ms + 50), () {
      clock.tick();
      startClock();
    });
  }

  void stopClock() => _timer?.cancel();

  Future<void> start() async {
    unawaited(hub.records.removePrefix('public:/rooms/'));
    await _restoreFromCache();
    await auth.restore();
    _restored = true;
    _onSession();
    if (session.value != null) {
      unawaited(auth.student.refresh());
      unawaited(syncCabinet(force: true));
    }
    final featuresResource = hub.watch(featuresSpec());
    featuresResource.addListener(() {
      final served = featuresResource.value.data;
      if (served != null) features.value = withFeatureOverrides(served);
    });
    final brandResource = hub.watch(brandSpec());
    brandResource.addListener(() => brand.value = brandFor(brandResource.value.data));
    final namesResource = hub.watch(teacherNamesSpec());
    namesResource.addListener(() {
      final served = namesResource.value.data;
      if (served != null) names.addAll(served);
    });
    final groupsResource = hub.watch(groupsSpec());
    groupsResource.addListener(() {
      final list = groupsResource.value.data;
      if (list != null && list.isNotEmpty) groups.value = list;
    });
    bindPackage();
    unawaited(updates.check());
    unawaited(syncFeed());
  }

  Future<bool> syncFeed() => _feeding ??= _syncFeed().whenComplete(() => _feeding = null);

  Future<bool> _syncFeed() async {
    final source = feed;
    if (source == null) return false;
    final result = await source.update(bytes);
    if (result.bytes case final next?) await applyData(next);
    return result.outcome != FeedOutcome.unreachable;
  }

  Future<void> applyData(SeedBytes next) async {
    bytes = next;
    _planData = null;
    book = next.sessionBook;
    names.addAll((jsonDecode(utf8.decode(next.teachers)) as Map<String, dynamic>).cast<String, String>());
    await hub.replaceSeed(SeedStore(next));
    final code = store.selection.value.group;
    final startup = await parseStartup(next, code);
    if (startup.groups.isNotEmpty) groups.value = startup.groups;
    if (startup.loaded != null && store.selection.value.group == code) {
      _loaded = startup.loaded;
      model.value = _makeModel();
    }
    _teacherSignature = 0;
    _onTeacher();
    dataVersion.value = next.version;
  }

  Future<PlanBook>? _plans;
  Future<PlanData>? _planData;

  Future<PlanBook> plans() => _plans ??= rootBundle.loadString('assets/seed/plans.json', cache: false).then(PlanBook.parse);

  Future<PlanData> planData() => _planData ??= _loadPlanData();

  Future<PlanData> _loadPlanData() async {
    final book = await plans();
    return (book: book, teachers: await hub.subjectTeachers());
  }

  ({int version, String note})? get dataNote {
    final note = bytes.notes[store.selection.value.group];
    return note == null || note.note.isEmpty ? null : note;
  }

  void warmDirectories() {
    hub.watch(teachersSpec());
    hub.watch(roomsSpec());
  }

  Future<void> _restoreFromCache() async {
    final code = store.selection.value.group;
    if (_loaded != null || code.isEmpty) return;
    final pkg = await hub.local(packageSpec(code));
    if (pkg == null || _loaded != null || store.selection.value.group != code) return;
    _loaded = LoadedGroup(pkg: pkg, names: names);
    model.value = _makeModel();
  }

  void bindPackage() {
    final code = store.selection.value.group;
    _watched?.removeListener(_onPackage);
    if (code.isEmpty) return;
    _watched = hub.watch(packageSpec(code))..addListener(_onPackage);
    unawaited(_watched!.refresh());
  }

  void _onPackage() {
    final pkg = _watched?.value.data;
    if (pkg == null || pkg.code != store.selection.value.group) return;
    final current = _loaded;
    if (current != null && pkg.code == current.pkg.code && pkg.contentHash == current.pkg.contentHash && pkg.updatedAt == current.pkg.updatedAt) return;
    if (current != null && pkg.code == current.pkg.code && _older(pkg, current.pkg)) return;
    _loaded = LoadedGroup(pkg: pkg, names: current?.names ?? names);
    model.value = _makeModel();
  }

  bool _older(GroupPackage a, GroupPackage b) {
    final left = DateTime.tryParse(a.updatedAt), right = DateTime.tryParse(b.updatedAt);
    return left != null && right != null && left.isBefore(right);
  }

  Future<void> chooseGroup(String code, {int? subgroup}) async {
    final loaded = await _loadLocal(code);
    _loaded = loaded;
    store.setGroup(code, subgroup ?? (code == store.selection.value.group ? store.selection.value.subgroup : 0));
    if (store.prefs.value.activeTeacher.isNotEmpty) store.setPrefs((p) => p.copyWith(activeTeacher: '', lastTeacher: p.activeTeacher));
    model.value = _makeModel();
    bindPackage();
  }

  void showTeacherMode(bool teacher) {
    final prefs = store.prefs.value;
    if (!teacher && prefs.activeTeacher.isNotEmpty) {
      store.setPrefs((p) => p.copyWith(activeTeacher: '', lastTeacher: p.activeTeacher));
    } else if (teacher && prefs.activeTeacher.isEmpty && prefs.lastTeacher.isNotEmpty) {
      store.setPrefs((p) => p.copyWith(activeTeacher: p.lastTeacher));
    }
  }

  Future<LoadedGroup> _loadLocal(String code) async {
    final pkg = await hub.local(packageSpec(code));
    if (pkg != null) return LoadedGroup(pkg: pkg, names: _loaded?.names ?? names);
    try {
      return await parseGroup(bytes, code);
    } catch (_) {
      final fetched = await hub.fetch(packageSpec(code));
      return LoadedGroup(pkg: fetched, names: _loaded?.names ?? names);
    }
  }

  List<String> get ownSubjects => {for (final l in _loaded?.pkg.lessons ?? const <Lesson>[]) l.subject}.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

  void chooseSubgroup(int subgroup) {
    if (_loaded == null || subgroup == store.selection.value.subgroup) return;
    store.setSubgroup(subgroup);
    model.value = _makeModel();
  }

  Future<void> restoreBackup(Map<String, String> data) async {
    await store.importAll(data);
    final code = store.selection.value.group;
    if (code.isEmpty) return;
    _loaded = await _loadLocal(code);
    model.value = _makeModel();
    bindPackage();
  }

  Future<bool> refreshAll({bool force = true}) async {
    final group = store.selection.value.group;
    final groupList = hub.watch(groupsSpec(), refresh: false);
    var fed = false;
    await Future.wait([
      syncFeed().then((reached) => fed = reached),
      syncCabinet(force: force),
      groupList.refresh(),
      hub.watch(featuresSpec(), refresh: false).refresh(),
      hub.watch(teacherNamesSpec(), refresh: false).refresh(),
      if (group.isNotEmpty) hub.watch(changesSpec(group), refresh: false).refresh(),
      ?_watched?.refresh(),
      ?_teacherResource?.refresh(),
    ]);
    final main = _watched?.value ?? groupList.value;
    return fed || hub.api.enabled && main.error == null && !main.offline;
  }

  void dispose() {
    auth.book.removeListener(_onBook);
    model.removeListener(_onBook);
    session.removeListener(_onSession);
    store.prefs.removeListener(_onSession);
    store.own.removeListener(_onOwn);
    store.subjects.removeListener(_onSubjects);
    store.prefs.removeListener(_syncTeacher);
    model.removeListener(_onTeacher);
    _teacherResource?.removeListener(_onTeacher);
    _timer?.cancel();
    updates.dispose();
    clock.dispose();
  }
}

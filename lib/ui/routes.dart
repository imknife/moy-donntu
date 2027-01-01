import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import '../data/session_items.dart';
import '../domain/brand.dart';
import '../domain/time_utils.dart';
import 'admission_page.dart';
import 'aid_page.dart';
import 'books_page.dart';
import 'help_page.dart';
import 'news_page.dart';
import 'appearance_page.dart';
import 'common.dart';
import 'deadlines_page.dart';
import 'load_analysis.dart';
import 'directory_pages.dart';
import 'changes_page.dart';
import 'focus_page.dart';
import 'groups_pages.dart';
import 'lesson_page.dart';
import 'journal_page.dart';
import 'class_page.dart';
import 'roster_page.dart';
import 'mock_page.dart';
import 'motion.dart';
import 'note_editor.dart';
import 'notes_page.dart';
import 'profile.dart';
import 'schedule_screen.dart';
import 'scope.dart';
import 'notices_page.dart';
import 'settings_pages.dart';
import 'study_pages.dart';
import 'attendance_page.dart';
import 'badges_page.dart';
import 'compare_page.dart';
import 'own_lessons_page.dart';
import 'recap_page.dart';
import 'reminders_page.dart';
import 'results_page.dart';
import 'session_page.dart';
import 'share_sheet.dart';
import 'page_types.dart';
import 'pay_page.dart';
import 'dorm_pages.dart';
import 'money_pages.dart';
import 'quota_page.dart';
import 'plan_page.dart';
import 'stage3_pages.dart';
import 'subjects_page.dart';
import 'theme_page.dart';
import 'ticket_import.dart';
import 'tickets_page.dart';
import 'year_page.dart';

String _p(Map<String, String> params, String key) => params[key] ?? '';

const launchPages = {'next-exam', 'session', 'deadlines', 'deadlines?new=1', 'rooms', 'attendance', 'focus', 'import', 'changes', 'notifications', 'results', 'gradebook'};

const _launchWithSubject = ['ticket?', 'focus?', 'exam?'];

bool canLaunch(String page) => launchPages.contains(page) || _launchWithSubject.any(page.startsWith);

Widget _nextExam(BuildContext context) {
  final now = context.app.clock.value;
  final model = context.app.model.value;
  final exam = model == null ? null : upcomingSession(model, now.today, now.minute).where((x) => x.lesson.lesson.kind != 'consultation').firstOrNull;
  return exam == null ? const SessionPage() : ExamPage(subject: exam.lesson.lesson.subject);
}

final Map<String, PageBuilder> pageBuilders = {
  'group': (c, p) => ScheduleScreen(controller: c.app, previewGroup: _p(p, 'group')),
  'groups': (c, p) => const GroupsPage(),
  'changes': (c, p) => const ChangesPage(),
  'teachers': (c, p) => const TeachersPage(),
  'teacher': (c, p) => ScheduleScreen(controller: c.app, previewTeacher: _p(p, 'name')),
  'rooms': (c, p) => RoomsPage(building: p['building']),
  'room': (c, p) => RoomPage(room: _p(p, 'room'), date: p['date'], group: p['group']),
  'search': (c, p) => const SearchPage(),
  'lesson': (c, p) => LessonPage(date: parseYmd(_p(p, 'date')) ?? c.app.clock.value.today, lessonKey: _p(p, 'key'), group: _p(p, 'group'), subgroup: int.tryParse(_p(p, 'sub')) ?? 0),
  'notes': (c, p) => const NotesPage(),
  'deadlines': (c, p) => DeadlinesPage(create: p['new'] == '1'),
  'load': (c, p) => const LoadPage(),
  'note': (c, p) => NoteEditorPage(id: p['id']),
  'lesson-note': (c, p) => _lessonNote(c, p),
  'calendar': (c, p) => const CalendarExportPage(),
  'feedback': (c, p) => FeedbackPage(date: p['date'], group: p['group'], subject: p['subject'], num: int.tryParse(_p(p, 'num'))),
  'links': (c, p) => const LinksPage(),
  'about': (c, p) => const AboutPage(),
  'settings': (c, p) => const SettingsPage(),
  'appearance': (c, p) => const AppearancePage(),
  'appearance-theme': (c, p) => const ThemePage(),
  'lesson-colors': (c, p) => const LessonColorsPage(),
  'notification-settings': (c, p) => const NotificationSettingsPage(),
  'widgets': (c, p) => const NotificationSettingsPage(),
  'notifications': (c, p) => const NotificationsPage(),
  'privacy': (c, p) => const DataPage(),
  'sync': (c, p) => const DataPage(),
  'start-screen': (c, p) => const StartScreenPage(),
  'edit-profile': (c, p) => const ProfileEditPage(),
  'avatar-edit': (c, p) => const ProfileEditPage(),
  'bells': (c, p) => const BellsPage(),
  'academic': (c, p) => const AcademicPage(),
  'session': (c, p) => const SessionPage(),
  'exam': (c, p) => ExamPage(subject: _p(p, 'subject')),
  'next-exam': (c, p) => _nextExam(c),
  'cards': (c, p) => CardsPage(subject: _p(p, 'subject'), hard: p['only'] == 'hard'),
  'ticket': (c, p) => TicketPage(subject: _p(p, 'subject'), id: p['id']),
  'import': (c, p) => const ImportPage(),
  'mock': (c, p) => MockPage(subject: _p(p, 'subject')),
  'focus': (c, p) => FocusPage(subject: p['subject'], rest: p['rest'] == '1'),
  'recap': (c, p) => const RecapPage(),
  'year': (c, p) => const YearPage(),
  'results': (c, p) => const ResultsPage(),
  'subjects': (c, p) => const SubjectsPage(),
  'plan': (c, p) => PlanPage(group: _p(p, 'group')),
  'journal': (c, p) => const JournalPage(),
  'class': (c, p) => ClassPage(subject: _p(p, 'subject'), group: _p(p, 'group'), tab: int.tryParse(_p(p, 'tab')) ?? 0, day: _p(p, 'day')),
  'roster': (c, p) => RosterPage(group: _p(p, 'group')),
  'pay': (c, p) => PayPage(study: p['for'] == 'study', dorm: int.tryParse(_p(p, 'dorm')) ?? 0),
  'dorms': (c, p) => const DormsPage(),
  'dorm': (c, p) => DormPage(number: int.tryParse(_p(p, 'number')) ?? 0),
  'quotas': (c, p) => const QuotasPage(),
  'stipend': (c, p) => const StipendPage(),
  'budget': (c, p) => const BudgetPage(),
  'aid': (c, p) => const AidPage(),
  'aid-ground': (c, p) => AidGroundPage(id: int.tryParse(_p(p, 'id')) ?? 0),
  'help': (c, p) => const HelpPage(),
  'library': (c, p) => const LibraryPage(),
  'books': (c, p) => BooksPage(subject: _p(p, 'subject')),
  'news': (c, p) => const NewsPage(),
  'news-item': (c, p) => NewsItemPage(id: _p(p, 'id')),
  'admission': (c, p) => const AdmissionPage(),
  'directions': (c, p) => const DirectionsPage(),
  'apply': (c, p) => const ApplyPage(),
  'admission-events': (c, p) => const AdmissionEventsPage(),
  'admission-contacts': (c, p) => const AdmissionContactsPage(),
  'first-week': (c, p) => const FirstWeekPage(),
  'parents': (c, p) => const ParentsPage(),
  'subject': (c, p) => SubjectPage(name: _p(p, 'name')),
  'compare': (c, p) => ComparePage(left: p['left'], right: p['right']),
  'own-lessons': (c, p) => const OwnLessonsPage(),
  'attendance': (c, p) => const AttendancePage(),
  'badges': (c, p) => const BadgesPage(),
  'reminders': (c, p) => const RemindersPage(),
  ...stage3Pages,
};

Widget _lessonNote(BuildContext context, Map<String, String> p) {
  final app = context.app;
  final date = parseYmd(_p(p, 'date'));
  final key = _p(p, 'key');
  final own = app.store.selection.value.group;
  final group = p['group'] == null || p['group']!.isEmpty ? own : p['group']!;
  final model = group == own ? app.model.value : null;
  final item = date == null ? null : model?.findLesson(date, key);
  return NoteEditorPage(
    lessonKey: key.isEmpty ? null : key,
    lessonDate: date == null ? null : ymd(date),
    subject: item?.lesson.subject ?? p['subject'],
    kind: item?.lesson.kind ?? p['kind'],
  );
}

Route<dynamic>? generateAppRoute(RouteSettings settings, AppController controller) {
  final name = settings.name ?? '/';
  final uri = Uri.tryParse(name);
  if (uri == null) return null;
  final page = uri.path.replaceFirst(RegExp(r'^/'), '');
  if (page.isEmpty) return null;
  final builder = pageBuilders[page];
  return QuietRoute<void>(
    settings: settings,
    builder: (context) {
      if (builder == null) return const NotFoundPage();
      return ValueListenableBuilder<Features>(
        valueListenable: controller.features,
        builder: (context, features, _) => serviceVisible(page, features) ? builder(context, uri.queryParameters) : const NotFoundPage(),
      );
    },
  );
}

class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: 'Страница не найдена',
      children: [
        const EmptyBox(icon: 'search', title: 'Страница не найдена', text: 'Проверьте адрес страницы'),
        const VGap(12),
        PrimaryButton(label: 'Открыть расписание', onTap: () => context.openTab(1)),
      ],
    );
  }
}

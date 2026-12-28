import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import '../domain/ticket_import.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'derived.dart';
import 'focus_page.dart';
import 'icons.dart';
import 'scope.dart';
import 'session_page.dart';
import 'sheet.dart';
import 'theme.dart';
import 'widgets.dart';

const _previewRows = 4;

typedef TicketSource = ({String name, Uint8List bytes});

Future<bool> showTicketImport(BuildContext context, {required String subject, String text = '', TicketSource? file}) async {
  final app = context.app;
  final added = await showAppSheet<({int fresh, int answers})>(context, title: 'Билеты', builder: (_) => _ImportBody(app: app, subject: subject, text: text, file: file));
  if (added == null || !context.mounted) return false;
  final done = added.fresh > 0 || added.answers == 0 ? 'Добавлено: ${added.fresh}' : 'Добавлены ответы: ${added.answers}';
  if (app.store.prefs.value.ticketAlerts || !app.native.available) {
    showToast(context, done);
  } else {
    showToast(context, done, action: 'Билет дня', onAction: () {
      app.store.setPrefs((p) => p.copyWith(ticketAlerts: true));
      app.native.requestNotifications();
    });
  }
  return true;
}

class _ImportBody extends StatefulWidget {
  const _ImportBody({required this.app, required this.subject, required this.text, this.file});
  final AppController app;
  final String subject;
  final String text;
  final TicketSource? file;

  @override
  State<_ImportBody> createState() => _ImportBodyState();
}

class _ImportBodyState extends State<_ImportBody> {
  late final TextEditingController _text = TextEditingController(text: widget.text);
  String? _file;
  String? _error;
  late List<TicketDraft> _drafts = parseTickets(widget.text);

  @override
  void initState() {
    super.initState();
    if (widget.file case final file?) _take(file);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _take(TicketSource file) {
    try {
      _drafts = parseTickets(ticketFileText(file.name, file.bytes));
      _file = file.name;
      _error = _drafts.isEmpty ? 'В файле нет текста' : null;
    } on TicketFileError catch (e) {
      _error = e.message;
    }
  }

  Future<void> _pick() async {
    final file = await widget.app.files.read();
    if (file != null && mounted) setState(() => _take(file));
  }

  void _add() {
    final store = widget.app.store;
    final before = store.topics.value;
    final answered = before.where((t) => t.answer.isNotEmpty).length;
    store.setTopics(addDrafts(store.topics.value, widget.subject, _drafts, 't${DateTime.now().microsecondsSinceEpoch}'));
    final fresh = store.topics.value.length - before.length;
    Navigator.of(context).pop((fresh: fresh, answers: store.topics.value.take(before.length).where((t) => t.answer.isNotEmpty).length - answered));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final answers = _drafts.where((d) => d.answer.isNotEmpty).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(widget.subject, style: T.caption.copyWith(color: c.muted))),
      if (_file == null) ...[
        SheetField(controller: _text, hint: 'Вставьте список вопросов', lines: 6, onChanged: () => setState(() => _drafts = parseTickets(_text.text))),
        Tap(
          label: 'Выбрать файл Word или txt',
          onTap: _pick,
          child: SizedBox(
            height: 48,
            child: Row(children: [AppIcon('file', size: 18, color: c.link), const SizedBox(width: 8), Text('Файл Word или txt', style: T.captionSemi.copyWith(color: c.link))]),
          ),
        ),
      ] else
        Row(children: [
          AppIcon('file', size: 18, color: c.text),
          const SizedBox(width: 8),
          Expanded(child: Text(_file!, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.subject.copyWith(color: c.text))),
          Tap(
            label: 'Убрать файл',
            onTap: () => setState(() {
              _file = null;
              _error = null;
              _drafts = parseTickets(_text.text);
            }),
            child: SizedBox(width: 48, height: 48, child: Center(child: AppIcon('close', size: 18, color: c.muted))),
          ),
        ]),
      if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_error!, style: T.caption.copyWith(color: c.danger))),
      if (_drafts.isNotEmpty) ...[
        SheetLabel('Найдено ${_drafts.length} ${plural(_drafts.length, 'билет', 'билета', 'билетов')}${answers > 0 ? ', с ответами $answers' : ''}'),
        for (final (i, d) in _drafts.take(_previewRows).indexed) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('${i + 1}. ${d.title}', maxLines: 2, overflow: TextOverflow.ellipsis, style: T.body.copyWith(color: c.text))),
        if (_drafts.length > _previewRows) Text('и ещё ${_drafts.length - _previewRows}', style: T.caption.copyWith(color: c.muted)),
      ],
      const SizedBox(height: 16),
      SheetButton(label: 'Добавить', enabled: _drafts.isNotEmpty, onTap: _add),
    ]);
  }
}

class ImportPage extends StatefulWidget {
  const ImportPage({super.key});

  @override
  State<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends State<ImportPage> {
  late final Future<({String text, TicketSource? file})?> _shared = _read();

  Future<({String text, TicketSource? file})?> _read() async {
    final shared = await context.app.native.takeShared();
    if (shared == null) return null;
    final bytes = shared.bytes;
    return (text: shared.text, file: bytes == null ? null : (name: shared.name, bytes: bytes));
  }

  Future<void> _choose(String subject, ({String text, TicketSource? file}) shared) async {
    final added = await showTicketImport(context, subject: subject, text: shared.text, file: shared.file);
    if (added && mounted) Navigator.of(context).pushReplacementNamed('/exam?subject=${Uri.encodeQueryComponent(subject)}');
  }

  @override
  Widget build(BuildContext context) {
    final subjects = focusSubjects(context.app);
    return FutureBuilder(
      future: _shared,
      builder: (context, snap) {
        final shared = snap.data;
        return PageScaffold(
          title: 'Билеты в предмет',
          children: [
            if (snap.connectionState != ConnectionState.done)
              const SkeletonBox()
            else if (shared == null)
              const EmptyBox(icon: 'file', title: 'Файл не открылся')
            else if (subjects.isEmpty)
              EmptyBox(icon: 'people', title: 'Группа не выбрана', actionLabel: 'Выбрать группу', onAction: () => context.open('groups'))
            else
              RowsCard(children: [for (final s in subjects) MenuRow(icon: 'lecture', title: s, onTap: () => _choose(s, shared))]),
          ],
        );
      },
    );
  }
}

import 'package:flutter/material.dart';

import '../data/auth.dart';
import '../domain/books.dart';
import 'common.dart';
import 'flow_page.dart';
import 'pay_page.dart';
import 'scope.dart';
import 'search_everywhere.dart' show modelSubjects;
import 'student_pages.dart';
import 'theme.dart';

class BooksPage extends StatefulWidget {
  const BooksPage({super.key, this.subject = ''});
  final String subject;

  @override
  State<BooksPage> createState() => _BooksPageState();
}

class _BooksPageState extends State<BooksPage> {
  late final TextEditingController _field = TextEditingController(text: widget.subject);
  late String _query = widget.subject.trim();
  AceResource<List<Book>>? _found;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_found == null && _query.isNotEmpty) _found = context.app.auth.books(_query);
  }

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _pick(String subject) {
    _field.text = subject;
    _search(subject);
  }

  void _search(String text) {
    final query = text.trim();
    if (query.length < 3 || query == _query) return;
    setState(() {
      _query = query;
      _found = context.app.auth.books(query);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final found = _found;
    return FlowPage(title: 'Книги', detail: 'Учебники и методички из кабинета', children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: TextField(
          controller: _field,
          textInputAction: TextInputAction.search,
          onSubmitted: _search,
          style: T.body.copyWith(color: c.text),
          decoration: InputDecoration(hintText: 'Предмет или автор', hintStyle: T.body.copyWith(color: c.muted), filled: true, fillColor: c.background, border: OutlineInputBorder(borderRadius: rounded(14), borderSide: BorderSide.none)),
        ),
      ),
      if (found == null)
        for (final s in modelSubjects(context.app.model.value)) FlowLine(title: s, onTap: () => _pick(s))
      else
        AceView<List<Book>>(
          key: ValueKey(_query),
          resource: found,
          signInTitle: 'Нужен вход в кабинет',
          signInText: 'Библиотека открыта студентам ДонНТУ',
          builder: (context, books) {
            final own = [for (final b in books) if (b.own) b];
            final other = [for (final b in books) if (!b.own) b];
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (books.isEmpty) const EmptyBox(icon: 'knowledge', title: 'Ничего не нашлось', text: 'Попробуйте одно-два слова из названия'),
              for (final (title, list) in [('ДонНТУ', own), ('IPRbooks и другие', other)])
                if (list.isNotEmpty) ...[
                  FlowHead(title, value: '${list.length}'),
                  for (final b in list)
                    FlowLine(
                      title: b.title,
                      detail: [if (b.authors.isNotEmpty) b.authors, if (b.year.isNotEmpty) b.year].join(' · '),
                      onTap: () => openLink(context, b.url),
                    ),
                ],
            ]);
          },
        ),
    ]);
  }
}

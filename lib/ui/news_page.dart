import 'package:flutter/material.dart';

import '../data/resources.dart';
import '../domain/news.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'flow_page.dart';
import 'derived.dart';
import 'pay_page.dart';
import 'scope.dart';
import 'theme.dart';
import 'type_settings.dart';
import 'widgets.dart';

String newsDay(DateTime day, DateTime today) => switch (today.difference(day).inDays) {
      0 => 'Сегодня',
      1 => 'Вчера',
      _ => day.year == today.year ? formatDayDate(day) : '${formatDayDate(day)} ${day.year}',
    };

class NewsPage extends StatefulWidget {
  const NewsPage({super.key});

  @override
  State<NewsPage> createState() => _NewsPageState();
}

class _NewsPageState extends State<NewsPage> {
  NewsFeed _feed = NewsFeed.all;
  bool _asked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    context.app.news.refresh(_feed);
  }

  void _show(int index) {
    setState(() => _feed = NewsFeed.values[index]);
    context.app.news.refresh(_feed);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ValueListenableBuilder<ResourceState<List<NewsItem>>>(
      valueListenable: app.news.feeds[_feed]!,
      builder: (context, state, _) {
        final today = app.clock.value.today;
        final items = state.data ?? const <NewsItem>[];
        return FlowPage(title: 'Новости', detail: state.offline ? 'Без сети, сохранённые' : 'donntu.ru', children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SegmentedPill(options: const ['Все', 'Конкурсы'], value: _feed.index, onChanged: _show, height: 40),
          ),
          if (items.isEmpty && state.error == null)
            for (var i = 0; i < 4; i++) const Padding(padding: EdgeInsets.fromLTRB(20, 8, 20, 8), child: SkeletonBox(height: 64))
          else if (items.isEmpty)
            Padding(padding: const EdgeInsets.all(20), child: EmptyBox(icon: 'link', title: 'Сайт не ответил', actionLabel: 'Повторить', onAction: () => app.news.refresh(_feed, force: true))),
          if (items.firstOrNull case final first? when first.image.isNotEmpty) _NewsCover(item: first, day: newsDay(first.day, today)),
          for (final item in items.skip(items.firstOrNull?.image.isNotEmpty ?? false ? 1 : 0)) _NewsLine(item: item, day: newsDay(item.day, today)),
          if (items.isNotEmpty) ...[
            const FlowRule(),
            FlowLine(icon: 'sync', title: state.loading ? 'Обновляется' : 'Обновить', chevron: false, onTap: () => app.news.refresh(_feed, force: true)),
            FlowLine(icon: 'link', title: 'Все новости на сайте', onTap: () => openLink(context, 'https://donntu.ru/news')),
          ],
        ]);
      },
    );
  }
}

class _NewsLine extends StatelessWidget {
  const _NewsLine({required this.item, required this.day});
  final NewsItem item;
  final String day;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Tap(
      label: '${item.title}, $day',
      onTap: () => context.open('news-item', {'id': item.id}),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: T.subject.copyWith(color: c.text)),
              const SizedBox(height: 2),
              Text(day, style: T.caption.copyWith(color: c.muted)),
            ]),
          ),
          if (item.image.isNotEmpty) ...[const SizedBox(width: 14), NewsPicture(url: item.image, width: 96, height: 64)],
        ]),
      ),
    );
  }
}

class _NewsCover extends StatelessWidget {
  const _NewsCover({required this.item, required this.day});
  final NewsItem item;
  final String day;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        child: Tap(
          label: '${item.title}, $day',
          onTap: () => context.open('news-item', {'id': item.id}),
          child: ClipRRect(
            borderRadius: rounded(20),
            child: Stack(alignment: Alignment.bottomLeft, children: [
              NewsPicture(url: item.image, width: double.infinity, height: 200),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 48, 16, 14),
                decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xB8000000), Color(0xD9000000)])),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(item.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: T.heading.copyWith(color: Colors.white)),
                  Text(day, style: T.caption.copyWith(color: Colors.white)),
                ]),
              ),
            ]),
          ),
        ),
      );
}

class NewsPicture extends StatelessWidget {
  const NewsPicture({super.key, required this.url, required this.height, this.width});
  final String url;
  final double height;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: rounded(14),
        child: Container(
          width: width ?? double.infinity,
          height: height,
          color: c.track,
          child: Image.network(url, fit: BoxFit.cover, cacheWidth: 640, errorBuilder: (_, _, _) => const SizedBox.expand()),
        ),
      ),
    );
  }
}

class NewsItemPage extends StatefulWidget {
  const NewsItemPage({super.key, required this.id});
  final String id;

  @override
  State<NewsItemPage> createState() => _NewsItemPageState();
}

class _NewsItemPageState extends State<NewsItemPage> {
  bool _asked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    if (context.app.news.find(widget.id) != null) return;
    for (final feed in NewsFeed.values) {
      context.app.news.refresh(feed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ListenableBuilder(
      listenable: Listenable.merge(app.news.feeds.values.toList()),
      builder: (context, _) {
        final c = context.pal;
        final item = app.news.find(widget.id);
        if (item == null) {
          final loading = app.news.feeds.values.any((f) => f.value.loading);
          return PageScaffold(title: 'Новость', children: [
            if (loading) const SkeletonBox(height: 200) else EmptyBox(icon: 'link', title: 'Новости нет в телефоне', actionLabel: 'Открыть на сайте', onAction: () => openLink(context, 'https://donntu.ru${widget.id}')),
          ]);
        }
        return PageScaffold(title: newsDay(item.day, app.clock.value.today), children: [
          Text(item.title.cased, style: T.title.copyWith(color: c.text)),
          const VGap(12),
          if (item.image.isNotEmpty) ...[NewsPicture(url: item.image, height: 200), const VGap(12)],
          for (final p in item.text) Padding(padding: const EdgeInsets.only(bottom: 10), child: SelectableText(p, style: T.body.copyWith(color: c.text))),
          const VGap(8),
          for (final (title, url) in item.links.take(12)) ContactRow(icon: url.contains(RegExp(r'\.(pdf|docx?|xlsx?)$')) ? 'file' : 'link', title: title, url: url),
          const VGap(12),
          PrimaryButton(label: 'Открыть на сайте', secondary: true, onTap: () => openLink(context, item.url)),
        ]);
      },
    );
  }
}

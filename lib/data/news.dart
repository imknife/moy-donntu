import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../domain/news.dart';
import 'records.dart';
import 'resources.dart';

class NewsError implements Exception {
  const NewsError();

  @override
  String toString() => 'Сайт ДонНТУ не ответил';
}

class NewsService {
  NewsService(this._records, {HttpClient Function()? factory, int Function()? clock})
      : _factory = factory ?? HttpClient.new,
        _now = clock ?? (() => DateTime.now().millisecondsSinceEpoch);

  static const pause = 3 * 3600000;
  static const _limit = 3 * 1024 * 1024;
  static const _timeout = Duration(seconds: 15);

  final Records _records;
  final HttpClient Function() _factory;
  final int Function() _now;
  final Map<NewsFeed, ValueNotifier<ResourceState<List<NewsItem>>>> feeds = {for (final f in NewsFeed.values) f: ValueNotifier(const ResourceState())};
  final Map<NewsFeed, int> _loadedAt = {};
  final Map<NewsFeed, Future<void>> _running = {};

  Future<void> refresh(NewsFeed feed, {bool force = false}) => _running[feed] ??= _run(feed, force).whenComplete(() {
        _running.remove(feed);
      });

  NewsItem? find(String id) {
    for (final feed in feeds.values) {
      for (final item in feed.value.data ?? const <NewsItem>[]) {
        if (item.id == id) return item;
      }
    }
    return null;
  }

  Future<void> _run(NewsFeed feed, bool force) async {
    final state = feeds[feed]!;
    final key = 'news:${feed.name}';
    if (state.value.data == null) {
      try {
        final saved = jsonDecode(await _records.get(key) ?? '') as Map<String, dynamic>;
        _loadedAt[feed] = (saved['at'] as num).toInt();
        state.value = ResourceState(data: [for (final j in saved['items'] as List) NewsItem.fromJson(j as Map<String, dynamic>)]);
      } catch (_) {}
    }
    final old = state.value.data;
    final age = _now() - (_loadedAt[feed] ?? 0);
    if (!force && old != null && age >= 0 && age < pause) return;
    state.value = ResourceState(data: old, loading: true);
    try {
      final items = parseNews(await _get(feed.url));
      if (items.isEmpty) throw const NewsError();
      final merged = {for (final i in [...items, ...?old]) i.id: i};
      for (final i in items) {
        merged[i.id] = i;
      }
      final kept = (merged.values.toList()..sort((a, b) => b.time - a.time)).take(40).toList();
      _loadedAt[feed] = _now();
      state.value = ResourceState(data: kept);
      await _records.set(key, jsonEncode({'at': _loadedAt[feed], 'items': [for (final i in kept) i.toJson()]}));
    } catch (_) {
      state.value = old == null ? const ResourceState(error: NewsError()) : ResourceState(data: old, offline: true);
    }
  }

  Future<String> _get(String url) async {
    final client = _factory();
    try {
      final request = await client.getUrl(Uri.parse(url)).timeout(_timeout);
      final response = await request.close().timeout(_timeout);
      if (response.statusCode != 200) throw const NewsError();
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(_timeout)) {
        bytes.add(chunk);
        if (bytes.length > _limit) throw const NewsError();
      }
      return utf8.decode(bytes.takeBytes(), allowMalformed: true);
    } finally {
      client.close(force: true);
    }
  }
}

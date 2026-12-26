import 'package:flutter/material.dart';

import '../data/updater.dart';
import 'common.dart';
import 'derived.dart';
import 'icons.dart';
import 'scope.dart';
import 'settings_group.dart';
import 'sheet.dart';
import 'theme.dart';

String updateLabel(UpdateInfo info) => info.version.isEmpty ? 'сборка ${info.build}' : 'версия ${info.version} · сборка ${info.build}';

Future<void> showUpdateSheet(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.5),
    builder: (ctx) => const _UpdateDialog(),
  );
}

class _UpdateDialog extends StatelessWidget {
  const _UpdateDialog();

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Dialog(
      backgroundColor: c.background,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 14, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Padding(padding: const EdgeInsets.only(top: 4), child: Text('Доступно обновление', style: T.title.copyWith(fontSize: 22, height: 28 / 22, color: c.text)))),
                const SizedBox(width: 8),
                Tap(
                  label: 'Закрыть',
                  onTap: () => Navigator.of(context).maybePop(),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: c.surface, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: AppIcon('close', size: 18, color: c.text),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Padding(padding: const EdgeInsets.only(right: 6), child: const _UpdateBody()),
          ],
        ),
      ),
    );
  }
}

class _UpdateBody extends StatelessWidget {
  const _UpdateBody();

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final service = context.app.updates;
    return ValueListenableBuilder<UpdateState>(
      valueListenable: service,
      builder: (context, state, _) {
        final downloading = state.stage == UpdateStage.downloading;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (downloading) ...[
              Container(
                height: 6,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: c.track, borderRadius: BorderRadius.circular(3)),
                child: Align(alignment: Alignment.centerLeft, child: FractionallySizedBox(widthFactor: state.progress.clamp(0.02, 1.0), heightFactor: 1, child: ColoredBox(color: c.link))),
              ),
              const SizedBox(height: 8),
              Text('Скачивается ${(state.progress * 100).round()}%', style: T.caption.copyWith(color: c.muted)),
              const SizedBox(height: 12),
            ],
            if (state.stage == UpdateStage.failed && state.message.isNotEmpty) ...[
              Text(state.message, style: T.caption.copyWith(color: c.danger)),
              const SizedBox(height: 12),
            ],
            SheetButton(label: downloading ? 'Скачивается' : 'Обновить', enabled: !downloading && state.info != null, onTap: service.install),
          ],
        );
      },
    );
  }
}

class UpdateSection extends StatelessWidget {
  const UpdateSection({super.key});

  String _detail(UpdateState state) {
    final info = state.info;
    if (state.pending && info != null) return 'Доступна ${updateLabel(info)}';
    return switch (state.stage) {
      UpdateStage.checking => 'Проверяем…',
      UpdateStage.upToDate => 'Установлена последняя версия',
      UpdateStage.failed => state.message,
      _ => 'Нажмите, чтобы проверить',
    };
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ListenableBuilder(
      listenable: Listenable.merge([app.updates, app.store.prefs]),
      builder: (context, _) {
        final state = app.updates.value;
        final prefs = app.store.prefs.value;
        return SettingsGroup(title: 'Обновление', top: 16, children: [
          SettingsRow(
            icon: 'sync',
            title: state.pending ? 'Обновить приложение' : 'Проверить обновления',
            detail: _detail(state),
            onTap: state.pending ? () => showUpdateSheet(context) : () => app.updates.check(manual: true),
          ),
          SettingsRow(icon: 'privacy', title: 'Код тестировщика', detail: prefs.betaCode.isEmpty ? 'Не задан' : 'Задан', onTap: () => showBetaCodeSheet(context)),
          if (prefs.betaCode.isNotEmpty)
            SettingsToggle(
              title: 'Получать тестовые сборки',
              value: prefs.betaOn,
              onChanged: (v) {
                app.store.setPrefs((p) => p.copyWith(betaOn: v));
                app.updates.check(manual: true);
              },
            ),
        ]);
      },
    );
  }
}

Future<void> showBetaCodeSheet(BuildContext context) => showAppSheet<void>(context, title: 'Код тестировщика', builder: (ctx) => const _BetaCodeBody());

class _BetaCodeBody extends StatefulWidget {
  const _BetaCodeBody();

  @override
  State<_BetaCodeBody> createState() => _BetaCodeBodyState();
}

class _BetaCodeBodyState extends State<_BetaCodeBody> {
  late final TextEditingController _code = TextEditingController(text: context.app.store.prefs.value.betaCode);
  bool _wrong = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _save() {
    final value = _code.text.trim();
    if (value.isNotEmpty && !validBetaCode(value)) {
      setState(() => _wrong = true);
      return;
    }
    final app = context.app;
    app.store.setPrefs((p) => p.copyWith(betaCode: value, betaOn: value.isEmpty ? false : p.betaOn));
    Navigator.of(context).pop();
    showToast(context, value.isEmpty ? 'Код удалён' : 'Код сохранён');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _code,
          autocorrect: false,
          enableSuggestions: false,
          onChanged: (_) => setState(() => _wrong = false),
          style: T.body.copyWith(color: c.text),
          cursorColor: c.link,
          decoration: InputDecoration(
            hintText: 'Код',
            hintStyle: T.body.copyWith(color: c.muted),
            filled: true,
            fillColor: c.surface,
            contentPadding: const EdgeInsets.all(14),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          ),
        ),
        if (_wrong) ...[
          const SizedBox(height: 8),
          Text('Код может содержать буквы, цифры, дефис и подчёркивание, от 4 до 40 знаков', style: T.caption.copyWith(color: c.danger)),
        ],
        const SizedBox(height: 12),
        SheetButton(label: 'Сохранить', onTap: _save),
      ],
    );
  }
}

import 'dart:async';

import 'package:aurafit/core/error_reporter.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_theme.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/features/account/ledged_page.dart';
import 'package:aurafit/services/data_export.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:flutter/material.dart';

/// Shows the app once [open] has it ready. The launch screen stays up until
/// then, as long as that's soon.
///
/// If the diary on the phone can't be opened, or takes longer than
/// [patience], a page says so instead of the launch screen staying for good.
/// Nothing on it changes the diary: it's tried again, or copied.
Future<void> startUp(
  Future<Widget> Function() open, {
  void Function(Widget app) show = runApp,
  ShareService share = const MethodChannelShareService(),
  Duration patience = const Duration(seconds: 8),
  int attempt = 1,
}) async {
  final slow = Timer(patience, () => show(const StillOpeningPage()));
  try {
    final app = await open();
    slow.cancel();
    show(app);
  } on Object catch (error, stack) {
    slow.cancel();
    reportAuraError(error, stack, where: 'startup');
    show(
      DiaryClosedPage(
        // A new page each time, so its button can be pressed again.
        key: ValueKey(attempt),
        attempt: attempt,
        share: share,
        onRetry: () => startUp(
          open,
          show: show,
          share: share,
          patience: patience,
          attempt: attempt + 1,
        ),
      ),
    );
  }
}

/// The diary takes a while to open, like one of many years after an update.
class StillOpeningPage extends StatelessWidget {
  const StillOpeningPage({super.key});

  @override
  Widget build(BuildContext context) => const _StartPage(
    title: 'Opening your diary',
    children: [
      _Words(
        'This can take a moment after an update. Everything you’ve logged '
        'is still here.',
      ),
      SizedBox(height: 24),
      Center(child: CircularProgressIndicator()),
      SizedBox(height: 24),
      _Words(
        'If nothing happens for a few minutes, close the app and open it '
        'again. That’s safe.',
      ),
    ],
  );
}

/// The diary couldn't be opened. It's all still on the phone.
class DiaryClosedPage extends StatefulWidget {
  const DiaryClosedPage({
    super.key,
    required this.attempt,
    required this.share,
    required this.onRetry,
  });

  final int attempt;
  final ShareService share;
  final Future<void> Function() onRetry;

  @override
  State<DiaryClosedPage> createState() => _DiaryClosedPageState();
}

class _DiaryClosedPageState extends State<DiaryClosedPage> {
  var _trying = false;
  var _copying = false;
  var _notCopied = false;

  Future<void> _copy() async {
    setState(() {
      _copying = true;
      _notCopied = false;
    });
    var copied = true;
    try {
      await widget.share.shareDiary();
    } on Object catch (error, stack) {
      reportAuraError(error, stack, where: 'startup.copy');
      copied = false;
    }
    if (!mounted) return;
    setState(() {
      _copying = false;
      _notCopied = !copied;
    });
  }

  @override
  Widget build(BuildContext context) => _StartPage(
    title: 'Your diary didn’t open',
    children: [
      const _Words(
        'Nothing is deleted. Everything you’ve logged is still on this '
        'phone.',
      ),
      const SizedBox(height: 20),
      if (widget.attempt > 1 && !_trying) ...[
        const FormProblem(
          'It still didn’t open. Restart your phone, make some free space on '
          'it, and look for an update of the app.',
        ),
        const SizedBox(height: 14),
      ],
      AuraKey(
        _trying ? 'Opening…' : 'Try again',
        onPressed: _trying || _copying
            ? null
            : () {
                setState(() => _trying = true);
                unawaited(widget.onRetry());
              },
      ),
      const SizedBox(height: 28),
      const _Words(
        'Please don’t uninstall the app or clear its data. That would delete '
        'what isn’t in your account yet. You can also save a copy of your '
        'diary. It doesn’t open like a normal file, but all your logs are in '
        'it.',
      ),
      const SizedBox(height: 14),
      AuraKey(
        _copying ? 'Copying…' : 'Save a copy',
        tone: KeyTone.ice,
        onPressed: _trying || _copying ? null : _copy,
      ),
      if (_notCopied) ...[
        const SizedBox(height: 12),
        const FormProblem('The copy couldn’t be made. Please try again.'),
      ],
    ],
  );
}

/// A page of its own, with none of the app under it: the app needs the
/// diary for everything, down to who draws its titles.
class _StartPage extends StatelessWidget {
  const _StartPage({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'AURA FIT AI',
    debugShowCheckedModeBanner: false,
    theme: buildAuraTheme(),
    home: Builder(
      builder: (context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              children: [
                Semantics(
                  header: true,
                  liveRegion: true,
                  child: Text(
                    title,
                    style: headingStyle(
                      context,
                      28,
                      color: AuraColors.volt,
                      height: 1.1,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ...children,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _Words extends StatelessWidget {
  const _Words(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: AuraType.body(16, color: AuraColors.soft));
}

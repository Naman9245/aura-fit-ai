import 'dart:async';

import 'package:aurafit/core/format.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/data/sync/refused_changes.dart';
import 'package:aurafit/data/sync/sync_controller.dart';
import 'package:aurafit/features/nutrition/log_meal_screen.dart';
import 'package:aurafit/features/shell/diary.dart';
import 'package:aurafit/features/today/health_sheets.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:aurafit/widgets/sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// What the account wouldn't take: each one with why, and what can be done
/// about it.
Future<void> showRefusedSheet(BuildContext context) =>
    showAuraSheet<void>(context, builder: (context) => const _RefusedSheet());

class _RefusedSheet extends ConsumerWidget {
  const _RefusedSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final changes = ref.watch(refusedChangesProvider).value ?? const [];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Not in your account'),
        const SizedBox(height: 4),
        Text(
          changes.isEmpty
              ? 'Nothing is stuck here any more.'
              : 'Your account won’t take '
                    '${changes.length == 1 ? 'this entry' : 'these entries'} '
                    'as ${changes.length == 1 ? 'it is' : 'they are'}. '
                    'Everything else is saved as usual.',
          style: AuraType.body(16, height: 1.35, color: AuraColors.soft),
        ),
        for (final change in changes) ...[
          const SizedBox(height: 12),
          _RefusedCard(change, key: ValueKey(change.row)),
        ],
        const SizedBox(height: 16),
        AuraKey(
          'Done',
          tone: KeyTone.ice,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

class _RefusedCard extends ConsumerStatefulWidget {
  const _RefusedCard(this.change, {super.key});

  final RefusedChange change;

  @override
  ConsumerState<_RefusedCard> createState() => _RefusedCardState();
}

class _RefusedCardState extends ConsumerState<_RefusedCard> {
  var _busy = false;

  /// How trying again went, when it didn't work.
  String? _said;

  RefusedChange get _change => widget.change;

  /// What changes it, for the kinds that have a page for that.
  Future<void> Function()? get _edit => switch (_change.table) {
    'meal_entries' => _editMeal,
    'weight_logs' => _editWeight,
    // What's in use, not targets from before.
    'profiles' || 'goals' when !_change.canRemove => _editPlan,
    _ => null,
  };

  Future<void> _editMeal() async {
    final undo = undoBar(context);
    final db = ref.read(appDatabaseProvider);
    final entry = await (db.select(
      db.mealEntries,
    )..where((it) => it.id.equals(_change.id))).getSingleOrNull();
    if (entry == null || !mounted) return;
    final done = await showEditMealEntrySheet(context, entry);
    if (done != null) undo(done);
  }

  Future<void> _editWeight() async {
    final undo = undoBar(context);
    final db = ref.read(appDatabaseProvider);
    final weighIn = await (db.select(
      db.weightLogs,
    )..where((it) => it.id.equals(_change.id))).getSingleOrNull();
    if (weighIn == null || !mounted) return;
    await showWeightSheet(
      context,
      ref,
      day: weighIn.day,
      existing: weighIn,
      startKg: weighIn.weightKg,
      onUndo: undo,
    );
  }

  Future<void> _editPlan() async {
    final router = GoRouter.of(context);
    // This sheet, and the account's under it.
    Navigator.of(context).popUntil((route) => route is PageRoute);
    unawaited(router.push(Routes.editDetails));
  }

  Future<void> _tryAgain() async {
    setState(() {
      _busy = true;
      _said = null;
    });
    final taken = await ref
        .read(syncControllerProvider.notifier)
        .tryAgain(_change.row);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _said = switch (taken) {
        true => null,
        false => 'Your account still won’t take it.',
        null => 'Couldn’t reach your account. Try again once you’re online.',
      };
    });
  }

  Future<void> _remove() async {
    final changes = RefusedChanges(ref.read(appDatabaseProvider));
    final sync = ref.read(syncControllerProvider.notifier);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Remove it?'),
        content: Text(
          '${_change.name} goes from this phone, and it can’t be undone. An '
          'older version in your account goes too.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep it'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AuraColors.amber),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    await changes.remove(_change);
    unawaited(sync.syncNow());
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final soft = AuraType.body(14.5, height: 1.35, color: AuraColors.soft);
    final edit = _edit;
    return AuraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_change.name, style: text.titleMedium),
          if (_change.day case final day?) Text(formatDay(day), style: soft),
          const SizedBox(height: 6),
          Text(_change.why, style: soft.copyWith(color: AuraColors.ink)),
          if (_said case final said?) ...[
            const SizedBox(height: 6),
            Semantics(liveRegion: true, child: Text(said, style: soft)),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (edit != null)
                AuraKey(
                  'Edit',
                  small: true,
                  onPressed: _busy ? null : () => unawaited(edit()),
                ),
              AuraKey(
                _busy ? 'Trying…' : 'Try again',
                small: true,
                tone: KeyTone.white,
                onPressed: _busy ? null : _tryAgain,
              ),
              if (_change.canRemove)
                AuraKey(
                  'Remove',
                  small: true,
                  tone: KeyTone.white,
                  onPressed: _busy ? null : _remove,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

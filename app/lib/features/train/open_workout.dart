import 'package:aurafit/core/error_reporter.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/data/workout_repository.dart';
import 'package:aurafit/features/shell/diary.dart';
import 'package:aurafit/features/train/workout_screen.dart';
import 'package:aurafit/services/goals.dart' show titleCase;
import 'package:aurafit/services/workouts.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Opens [workout]. With another left unfinished, that one comes first:
/// carry on with it, or save or drop it to make room.
Future<void> startWorkout(
  BuildContext context,
  WidgetRef ref,
  PlannedWorkout workout,
) async {
  final open = ref.read(workoutDraftProvider).value;
  if (open != null) {
    final choice = await showDialog<_Open>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('You have a workout open'),
        content: Text(
          '${titleCase(open.workout.title)}, ${_soFar(open)}. What about it?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(_Open.drop),
            child: const Text('Don’t save it'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(_Open.save),
            child: const Text('Save it'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(_Open.carryOn),
            child: const Text('Carry on with it'),
          ),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice == _Open.carryOn) return _carryOn(context, open);
    final gone = await _put(
      ScaffoldMessenger.of(context),
      ref.read(workoutRepositoryProvider),
      open,
      save: choice == _Open.save,
    );
    if (!gone || !context.mounted) return;
  }
  _open(context, WorkoutArgs(workout: workout));
}

void _open(BuildContext context, WorkoutArgs args) {
  if (WorkoutScreen.isOpen) return;
  context.push(Routes.workout, extra: args).ignore();
}

enum _Open { carryOn, save, drop }

void _carryOn(BuildContext context, WorkoutDraft draft) =>
    _open(context, WorkoutArgs.carryOn(draft));

/// Puts an unfinished workout away: saved with the sets that are done, or
/// dropped. False when the phone couldn't, and it's still there.
Future<bool> _put(
  ScaffoldMessengerState messenger,
  WorkoutRepository repo,
  WorkoutDraft draft, {
  required bool save,
}) async {
  try {
    await (save
        ? repo.saveDraftAsDone(draft)
        : repo.dropDraft(draft.sessionId));
    return true;
  } on Object catch (error, stack) {
    reportAuraError(error, stack, where: 'workout.put_away');
    if (messenger.mounted) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'That didn’t work. Your workout is still here, so please try '
              'again.',
            ),
          ),
        );
    }
    return false;
  }
}

String _soFar(WorkoutDraft draft) =>
    '${draft.done} of ${draft.total} sets done';

/// The workout left unfinished, when there is one: Android ended the app in
/// the middle of it, or the phone ran out. Carry on where it was, save what's
/// done, or drop it, with Undo.
class OpenWorkoutCard extends ConsumerStatefulWidget {
  const OpenWorkoutCard({
    super.key,
    this.show = true,
    this.padding = EdgeInsets.zero,
  });

  /// Off, it takes no room.
  final bool show;

  /// Around the card, only while there is one.
  final EdgeInsetsGeometry padding;

  @override
  ConsumerState<OpenWorkoutCard> createState() => _OpenWorkoutCardState();
}

class _OpenWorkoutCardState extends ConsumerState<OpenWorkoutCard> {
  var _busy = false;

  Future<void> _away(WorkoutDraft draft, {required bool save}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(workoutRepositoryProvider);
    final gone = await _put(messenger, repo, draft, save: save);
    if (mounted) setState(() => _busy = false);
    if (!gone || !messenger.mounted) return;
    if (save) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Saved with ${_soFar(draft)}')));
    } else {
      showUndoOn(
        messenger,
        UndoAction(
          message: 'Dropped ${titleCase(draft.workout.title)}',
          undo: () => repo.bringBackDraft(draft),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(workoutDraftProvider).value;
    if (draft == null || !widget.show) return const SizedBox.shrink();
    return Padding(
      padding: widget.padding,
      child: AuraCard(
        radius: 36,
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Your workout is still open',
              style: AuraType.body(15, color: AuraColors.soft),
            ),
            const SizedBox(height: 4),
            Text(
              titleCase(draft.workout.title),
              style: headingStyle(context, 22, color: AuraColors.volt),
            ),
            const SizedBox(height: 4),
            Text(_soFar(draft), style: AuraType.body(16)),
            const SizedBox(height: 14),
            AuraKey(
              'Carry on',
              icon: AuraIcons.play,
              onPressed: _busy ? null : () => _carryOn(context, draft),
            ),
            Row(
              children: [
                Expanded(
                  child: AuraKey(
                    'Save as it is',
                    tone: KeyTone.link,
                    small: true,
                    onPressed: _busy ? null : () => _away(draft, save: true),
                  ),
                ),
                Expanded(
                  child: AuraKey(
                    'Don’t save',
                    tone: KeyTone.link,
                    small: true,
                    onPressed: _busy ? null : () => _away(draft, save: false),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

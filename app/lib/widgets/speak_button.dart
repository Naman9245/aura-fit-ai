import 'package:aurafit/data/providers.dart';
import 'package:aurafit/services/speech.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Listens with the phone's speech recognizer and adds what it heard to
/// [controller], after anything already typed. The first time, it says who's
/// listening before anything does. When the phone can't listen, it says to
/// use the keyboard's mic.
Future<bool> speakInto(
  BuildContext context,
  WidgetRef ref,
  TextEditingController controller,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final speech = ref.read(speechInputProvider);
  if (!await _knowsWhoListens(context, ref)) return false;
  final result = await speech.listen(prompt: 'Say what you ate');
  switch (result.status) {
    case SpeechStatus.heard:
      HapticFeedback.selectionClick().ignore();
      final before = controller.text.trim();
      final text = before.isEmpty ? result.text : '$before, ${result.text}';
      controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
      return true;
    case SpeechStatus.cancelled:
      return false;
    case SpeechStatus.unavailable:
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'This phone can’t listen here. Use the mic on your keyboard '
            'instead.',
          ),
        ),
      );
      return false;
  }
}

/// Another app hears the person, and may send the sound on, so they're told
/// before it first opens. Asked again until they say OK, and never after.
Future<bool> _knowsWhoListens(BuildContext context, WidgetRef ref) async {
  final data = ref.read(accountDataProvider);
  if (await data.knowsWhoListens()) return true;
  if (!context.mounted) return false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => const _WhoListens(),
  );
  if (ok != true) return false;
  await data.toldWhoListens();
  return true;
}

/// Who hears the voice and who reads the words: they aren't the same.
class _WhoListens extends StatelessWidget {
  const _WhoListens();

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Your phone listens, not AURA'),
    content: const Text(
      'The mic opens your phone’s own speech app, Google’s on most phones. '
      'It hears you, and may send the sound to its maker to turn it into '
      'words.\n\n'
      'AURA gets the words, never the sound. Google’s Gemini then reads '
      'them, the same as a meal you type.',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(false),
        child: const Text('Not now'),
      ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(true),
        child: const Text('OK, listen'),
      ),
    ],
  );
}

/// A round mic button that fills [controller] with what's said, then calls
/// [onHeard].
class SpeakButton extends ConsumerStatefulWidget {
  const SpeakButton({super.key, required this.controller, this.onHeard});

  final TextEditingController controller;
  final VoidCallback? onHeard;

  @override
  ConsumerState<SpeakButton> createState() => _SpeakButtonState();
}

class _SpeakButtonState extends ConsumerState<SpeakButton> {
  /// From a tap until it's heard: a second tap doesn't ask or listen again.
  var _speaking = false;

  Future<void> _speak() async {
    if (_speaking) return;
    _speaking = true;
    try {
      if (await speakInto(context, ref, widget.controller) && mounted) {
        widget.onHeard?.call();
      }
    } finally {
      _speaking = false;
    }
  }

  @override
  Widget build(BuildContext context) => RoundKey(
    AuraIcons.mic,
    label: 'Speak your meal',
    tone: KeyTone.volt,
    iconSize: 22,
    onPressed: _speak,
  );
}

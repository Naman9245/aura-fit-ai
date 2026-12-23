import 'package:aurafit/services/speech.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Listens with the phone's speech recognizer and adds what it heard to
/// [controller], after anything already typed. When the phone can't listen,
/// it says to use the keyboard's mic.
Future<bool> speakInto(
  BuildContext context,
  WidgetRef ref,
  TextEditingController controller,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final result = await ref
      .read(speechInputProvider)
      .listen(prompt: 'Say what you ate');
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

/// A round mic button that fills [controller] with what's said, then calls
/// [onHeard].
class SpeakButton extends ConsumerWidget {
  const SpeakButton({super.key, required this.controller, this.onHeard});

  final TextEditingController controller;
  final VoidCallback? onHeard;

  @override
  Widget build(BuildContext context, WidgetRef ref) => RoundKey(
    AuraIcons.mic,
    label: 'Speak your meal',
    tone: KeyTone.volt,
    iconSize: 22,
    onPressed: () async {
      if (await speakInto(context, ref, controller)) onHeard?.call();
    },
  );
}

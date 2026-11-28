import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What came of listening.
enum SpeechStatus {
  /// Something was heard: [SpeechResult.text].
  heard,

  /// The person closed it, or nothing was heard.
  cancelled,

  /// The phone has no speech recognizer.
  unavailable,
}

@immutable
class SpeechResult {
  const SpeechResult(this.status, [this.text = '']);

  final SpeechStatus status;
  final String text;
}

/// Turns speech into text with the phone's own recognizer (Google's on most
/// Android phones), which asks for the microphone itself, so the app needs
/// no microphone permission.
abstract class SpeechInput {
  Future<SpeechResult> listen({required String prompt});
}

class PhoneSpeechInput implements SpeechInput {
  const PhoneSpeechInput();

  static const _channel = MethodChannel('com.naman9245.aurafit/speech');

  @override
  Future<SpeechResult> listen({required String prompt}) async {
    try {
      final result = await _channel.invokeMapMethod<String, Object?>('listen', {
        'prompt': prompt,
      });
      final text = (result?['text'] as String? ?? '').trim();
      return switch (result?['status']) {
        'unavailable' => const SpeechResult(SpeechStatus.unavailable),
        _ when text.isNotEmpty => SpeechResult(SpeechStatus.heard, text),
        _ => const SpeechResult(SpeechStatus.cancelled),
      };
    } on MissingPluginException {
      return const SpeechResult(SpeechStatus.unavailable);
    } on PlatformException {
      return const SpeechResult(SpeechStatus.unavailable);
    }
  }
}

final speechInputProvider = Provider<SpeechInput>(
  (ref) => const PhoneSpeechInput(),
);

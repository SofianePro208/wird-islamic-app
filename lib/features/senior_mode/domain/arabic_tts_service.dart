import '../../../core/platform/wird_platform_bridge.dart';

/// Abstraction over system Arabic Text-To-Speech so screens and tests can
/// safely handle devices without an installed Arabic voice pack.
abstract interface class ArabicTtsService {
  Future<bool> isAvailable();
  Future<bool> speak(String text, {double rate = 0.9});
  Future<void> stop();
  void setOnComplete(void Function()? handler);
}

/// Default Android TTS service backed by [WirdPlatformBridge] and native
/// `android.speech.tts.TextToSpeech` (zero third-party plugins).
final class NativeArabicTtsService implements ArabicTtsService {
  NativeArabicTtsService(this._bridge);

  final WirdPlatformBridge _bridge;

  @override
  Future<bool> isAvailable() => _bridge.isArabicTtsAvailable();

  @override
  Future<bool> speak(String text, {double rate = 0.9}) =>
      _bridge.speakArabic(text, rate: rate);

  @override
  Future<void> stop() => _bridge.stopArabicTts();

  @override
  void setOnComplete(void Function()? handler) {
    _bridge.setTtsCompleteHandler(handler);
  }
}

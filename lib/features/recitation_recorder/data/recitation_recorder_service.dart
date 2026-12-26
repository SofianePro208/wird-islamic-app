import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/platform/wird_platform_bridge.dart';
import '../domain/recorder_entities.dart';

/// Injectable service contract enabling deterministic unit tests without
/// requiring physical microphone hardware.
abstract interface class RecitationRecorderService {
  void setPlaybackCompleteHandler(void Function(String id)? onComplete);
  Future<bool> hasPermission();
  Future<bool> requestPermission();
  Future<bool> startRecording({
    required int surahId,
    required String surahNameAr,
    required int ayahNumber,
    required int pageNumber,
  });
  Future<RecitationRecording?> stopRecording();
  Future<void> cancelRecording();
  Future<bool> playRecording(String id);
  Future<void> stopPlayback();
  Future<List<RecitationRecording>> listRecordings();
  Future<bool> deleteRecording(String id);
  Future<bool> clearAllRecordings();
}

/// Native Android MethodChannel implementation delegating to
/// `RecitationRecorderManager.kt`.
final class NativeRecitationRecorderService
    implements RecitationRecorderService {
  NativeRecitationRecorderService({
    required this._bridge,
    MethodChannel? channel,
  }) : _channel =
           channel ?? const MethodChannel(WirdPlatformBridge.channelName);

  final WirdPlatformBridge _bridge;
  final MethodChannel _channel;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void setPlaybackCompleteHandler(void Function(String id)? onComplete) {
    _bridge.setRecorderPlaybackCompleteHandler(onComplete);
  }

  @override
  Future<bool> hasPermission() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('hasRecordPermission') ?? false;
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> requestPermission() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('requestRecordPermission') ??
          false;
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> startRecording({
    required int surahId,
    required String surahNameAr,
    required int ayahNumber,
    required int pageNumber,
  }) async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'startRecitationRecording',
            <String, Object>{
              'surahId': surahId,
              'surahNameAr': surahNameAr,
              'ayahNumber': ayahNumber,
              'pageNumber': pageNumber,
            },
          ) ??
          false;
    } on Object {
      return false;
    }
  }

  @override
  Future<RecitationRecording?> stopRecording() async {
    if (!_isAndroid) return null;
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'stopRecitationRecording',
      );
      if (raw == null) return null;
      return RecitationRecording.fromMap(raw);
    } on Object {
      return null;
    }
  }

  @override
  Future<void> cancelRecording() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<void>('cancelRecitationRecording');
    } on Object {
      // Safe no-op on teardown.
    }
  }

  @override
  Future<bool> playRecording(String id) async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'playRecitationRecording',
            <String, String>{'id': id},
          ) ??
          false;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> stopPlayback() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<void>('stopRecitationPlayback');
    } on Object {
      // Safe no-op.
    }
  }

  @override
  Future<List<RecitationRecording>> listRecordings() async {
    if (!_isAndroid) return const <RecitationRecording>[];
    try {
      final list = await _channel.invokeMethod<List<Object?>>(
        'listRecitationRecordings',
      );
      if (list == null) return const <RecitationRecording>[];
      return list
          .whereType<Map<Object?, Object?>>()
          .map(RecitationRecording.fromMap)
          .toList(growable: false);
    } on Object {
      return const <RecitationRecording>[];
    }
  }

  @override
  Future<bool> deleteRecording(String id) async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'deleteRecitationRecording',
            <String, String>{'id': id},
          ) ??
          false;
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> clearAllRecordings() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('clearRecitationRecordings') ??
          false;
    } on Object {
      return false;
    }
  }
}

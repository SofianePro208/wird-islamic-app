import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/mutashabihat_entities.dart';

MutashabihatIndex _parseMutashabihatJson(String raw) {
  final decoded = jsonDecode(raw) as Map<String, dynamic>;
  return MutashabihatIndex.fromJson(decoded);
}

/// Loads lazily, parses off the UI thread via [compute], and caches the
/// bundled offline Mutashabihat index once.
final class MutashabihatRepository {
  MutashabihatRepository({AssetBundle? bundle})
    : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  MutashabihatIndex? _cached;
  Future<MutashabihatIndex>? _inFlight;

  static const String assetPath = 'assets/data/mutashabihat_index.json';

  Future<MutashabihatIndex> loadIndex() async {
    final existing = _cached;
    if (existing != null) {
      return existing;
    }
    return _inFlight ??= _loadAndParse().whenComplete(() {
      _inFlight = null;
    });
  }

  Future<MutashabihatIndex> _loadAndParse() async {
    final raw = await _bundle.loadString(assetPath);
    final parsed = await compute(_parseMutashabihatJson, raw);
    _cached = parsed;
    return parsed;
  }
}

import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/mutashabihat_entities.dart';

/// Loads and caches the bundled offline Mutashabihat index once.
final class MutashabihatRepository {
  MutashabihatRepository({AssetBundle? bundle})
    : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  MutashabihatIndex? _cached;

  static const String assetPath = 'assets/data/mutashabihat_index.json';

  Future<MutashabihatIndex> loadIndex() async {
    if (_cached != null) {
      return _cached!;
    }
    final raw = await _bundle.loadString(assetPath);
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    _cached = MutashabihatIndex.fromJson(decoded);
    return _cached!;
  }
}

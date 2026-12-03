import 'dart:convert';

import 'package:flutter/services.dart';

/// Unit models + unit card faces + perk glyphs from art manifest.
class ArtLookup {
  ArtLookup._(this.unitModels, this.unitCards, this.perkIcons);

  final Map<String, String> unitModels;
  final Map<String, String> unitCards;
  final Map<String, String> perkIcons;

  static ArtLookup? _instance;

  static ArtLookup get instance {
    final v = _instance;
    if (v == null) throw StateError('ArtLookup.load() not called');
    return v;
  }

  static Future<ArtLookup> load() async {
    if (_instance != null) return _instance!;
    final raw = jsonDecode(
      await rootBundle.loadString('assets/art/manifest.json'),
    ) as Map<String, dynamic>;
    Map<String, String> prefixed(Map<String, dynamic>? src) =>
        Map<String, String>.from(
          src?.map((k, v) => MapEntry(k, 'assets/art/$v')) ?? {},
        );
    _instance = ArtLookup._(
      prefixed(raw['unitModels'] as Map<String, dynamic>?),
      prefixed(raw['unitCardArt'] as Map<String, dynamic>?),
      prefixed(raw['perks'] as Map<String, dynamic>?),
    );
    return _instance!;
  }

  String? modelFor(String unitId) => unitModels[unitId];
  String? unitCardFor(String unitId) => unitCards[unitId];
  String? perkIconFor(String perkId) => perkIcons[perkId];
}

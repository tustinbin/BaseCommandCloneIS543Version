import 'dart:convert';

import 'package:flutter/services.dart';

/// Loads compiled bible JSON from Flutter assets.
class ContentCatalog {
  ContentCatalog._({
    required this.starCards,
    required this.ownedAtSignup,
    required this.defaultStarterDeck,
    required this.artPaths,
  });

  final Map<String, StarCardDef> starCards;
  final List<String> ownedAtSignup;
  final List<DeckQty> defaultStarterDeck;
  final Map<String, String> artPaths;

  static ContentCatalog? _instance;

  static ContentCatalog get instance {
    final v = _instance;
    if (v == null) {
      throw StateError('ContentCatalog.load() has not been called');
    }
    return v;
  }

  static Future<ContentCatalog> load() async {
    if (_instance != null) return _instance!;

    final starJson = jsonDecode(
      await rootBundle.loadString('assets/content/star_cards.json'),
    ) as Map<String, dynamic>;
    final artJson = jsonDecode(
      await rootBundle.loadString('assets/art/manifest.json'),
    ) as Map<String, dynamic>;

    final cards = <String, StarCardDef>{};
    for (final raw in (starJson['cards'] as List<dynamic>)) {
      final m = raw as Map<String, dynamic>;
      final id = m['id'] as String;
      cards[id] = StarCardDef(
        id: id,
        name: m['name'] as String? ?? id,
        starter: m['starter'] as bool? ?? false,
        maxCopies: (m['maxCopies'] as num?)?.toInt() ?? 1,
        shopPrice: (m['priceCredits'] as num?)?.toInt(),
        effect: m['effect'] as String? ?? '',
        category: m['category'] as String? ?? 'other',
      );
    }

    final owned = (starJson['ownedAtSignup'] as List<dynamic>)
        .map((e) => e as String)
        .toList();
    final starter = (starJson['defaultStarterDeck'] as List<dynamic>)
        .map((e) {
          final m = e as Map<String, dynamic>;
          return DeckQty(
            starCardId: m['starCardId'] as String,
            quantity: (m['quantity'] as num).toInt(),
          );
        })
        .toList();

    final starArt = Map<String, String>.from(
      (artJson['starCards'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k, 'assets/art/$v'),
          ) ??
          {},
    );

    _instance = ContentCatalog._(
      starCards: cards,
      ownedAtSignup: owned,
      defaultStarterDeck: starter,
      artPaths: starArt,
    );
    return _instance!;
  }

  String? artFor(String starCardId) => artPaths[starCardId];

  /// Canonical starter deck entries from the bible (never mutate in-app).
  Map<String, int> get canonicalStarterEntries => {
        for (final e in defaultStarterDeck) e.starCardId: e.quantity,
      };
}

class StarCardDef {
  const StarCardDef({
    required this.id,
    required this.name,
    required this.starter,
    required this.maxCopies,
    this.shopPrice,
    this.effect = '',
    this.category = 'other',
  });

  final String id;
  final String name;
  final bool starter;
  final int maxCopies;
  final int? shopPrice;
  final String effect;
  final String category;

  /// Demo flat price when bible price is null.
  int get effectiveShopPrice => shopPrice ?? 100;

  /// Human label for deck-editor section headers.
  String get categoryLabel {
    switch (category) {
      case 'hero':
        return 'Heroes';
      case 'event':
        return 'Events';
      case 'attack':
        return 'Attack';
      case 'infantry_boost':
        return 'Infantry Boosts';
      case 'vehicle_boost':
        return 'Vehicle Boosts';
      case 'unit_boost':
        return 'Unit Boosts';
      case 'base_boost':
        return 'Base Boosts';
      case 'special_unit':
        return 'Special Units';
      default:
        return 'Other';
    }
  }
}

class DeckQty {
  const DeckQty({required this.starCardId, required this.quantity});

  final String starCardId;
  final int quantity;
}

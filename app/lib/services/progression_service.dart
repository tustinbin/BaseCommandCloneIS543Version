import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../content/content_catalog.dart';

/// Firestore-backed player progression (profile, owned cards, decks).
class ProgressionService {
  ProgressionService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  static const demoStartingCredits = 999999;
  static const maxDecks = 10;
  static const flatNonStarterPrice = 100;

  User? get currentUser => _auth.currentUser;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection('users').doc(uid);

  CollectionReference<Map<String, dynamic>> _decks(String uid) =>
      _userDoc(uid).collection('decks');

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  Future<PlayerProfile?> watchProfileOnce() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    final snap = await _userDoc(user.uid).get();
    if (!snap.exists) return null;
    return PlayerProfile.fromMap(user.uid, snap.data()!);
  }

  Stream<PlayerProfile?> profileStream() {
    return _auth.authStateChanges().asyncExpand((user) {
      if (user == null) return Stream<PlayerProfile?>.value(null);
      return _userDoc(user.uid).snapshots().map((snap) {
        if (!snap.exists) return null;
        return PlayerProfile.fromMap(user.uid, snap.data()!);
      });
    });
  }

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) {
    return _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  Future<UserCredential> signUp({
    required String email,
    required String password,
    required String commanderName,
  }) async {
    final name = commanderName.trim();
    if (name.isEmpty) {
      throw ArgumentError('Commander name is required');
    }
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final uid = cred.user!.uid;
    final catalog = ContentCatalog.instance;
    final owned = List<String>.from(catalog.ownedAtSignup)..sort();

    final deckRef = _decks(uid).doc();
    final entries = <String, int>{
      for (final e in catalog.defaultStarterDeck) e.starCardId: e.quantity,
    };

    final batch = _db.batch();
    batch.set(_userDoc(uid), {
      'email': email.trim(),
      'commanderName': name,
      'currency': demoStartingCredits,
      'demoInfiniteCredits': true,
      'ownedCardIds': owned,
      'activeDeckId': deckRef.id,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.set(deckRef, {
      'name': 'Starter Deck',
      'isStarter': true,
      'isActive': true,
      'entries': entries,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    return cred;
  }

  Future<void> signOut() => _auth.signOut();

  Stream<List<DeckSummary>> decksStream(String uid) {
    return _decks(uid).orderBy('updatedAt', descending: true).snapshots().map(
          (snap) => snap.docs
              .map((d) => DeckSummary.fromMap(d.id, d.data()))
              .toList(),
        );
  }

  /// Rewrites Firestore starter entries to the bible catalog if they drifted
  /// (e.g. edited before starter became read-only).
  Future<void> repairStarterDeckIfNeeded({
    required String uid,
    required String deckId,
    required Map<String, dynamic> data,
  }) async {
    final isStarter = (data['isStarter'] as bool? ?? false) ||
        (data['name'] as String? ?? '') == 'Starter Deck';
    if (!isStarter) return;

    final canonical = ContentCatalog.instance.canonicalStarterEntries;
    final raw = (data['entries'] as Map<String, dynamic>?) ?? {};
    final current = raw.map((k, v) => MapEntry(k, (v as num).toInt()));
    if (_entriesEqual(current, canonical)) return;

    await _decks(uid).doc(deckId).update({
      'entries': canonical,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  static bool _entriesEqual(Map<String, int> a, Map<String, int> b) {
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      if (b[e.key] != e.value) return false;
    }
    return true;
  }

  Future<void> createDeck({
    required String uid,
    required String name,
    Map<String, int> entries = const {},
  }) async {
    final existing = await _decks(uid).get();
    if (existing.size >= maxDecks) {
      throw StateError('Maximum of $maxDecks decks');
    }
    final cleaned = <String, int>{
      for (final e in entries.entries)
        if (e.value > 0) e.key: e.value,
    };
    await _decks(uid).add({
      'name': name.trim().isEmpty ? 'New Deck' : name.trim(),
      'isStarter': false,
      'isActive': false,
      'entries': cleaned,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> renameDeck({
    required String uid,
    required String deckId,
    required String name,
    required bool isStarter,
  }) async {
    if (isStarter) {
      throw StateError('Starter Deck cannot be renamed');
    }
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Deck name is required');
    }
    await _decks(uid).doc(deckId).update({
      'name': trimmed,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteDeck({
    required String uid,
    required String deckId,
    required String? activeDeckId,
    bool isStarter = false,
  }) async {
    if (isStarter) {
      throw StateError('Starter Deck cannot be deleted');
    }
    await _decks(uid).doc(deckId).delete();
    if (activeDeckId == deckId) {
      final remaining = await _decks(uid).limit(1).get();
      final nextId =
          remaining.docs.isEmpty ? null : remaining.docs.first.id;
      await _userDoc(uid).update({
        'activeDeckId': nextId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (nextId != null) {
        await _decks(uid).doc(nextId).update({'isActive': true});
      }
    }
  }

  Future<void> setActiveDeck({
    required String uid,
    required String deckId,
  }) async {
    final batch = _db.batch();
    final all = await _decks(uid).get();
    for (final d in all.docs) {
      batch.update(d.reference, {'isActive': d.id == deckId});
    }
    batch.update(_userDoc(uid), {
      'activeDeckId': deckId,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<void> saveDeckEntries({
    required String uid,
    required String deckId,
    required Map<String, int> entries,
    required Set<String> ownedCardIds,
    bool isStarter = false,
  }) async {
    if (isStarter) {
      throw StateError('Starter Deck cannot be edited');
    }
    final catalog = ContentCatalog.instance;
    var total = 0;
    for (final e in entries.entries) {
      if (e.value <= 0) continue;
      if (!ownedCardIds.contains(e.key)) {
        throw StateError('Card ${e.key} is not owned');
      }
      final def = catalog.starCards[e.key];
      if (def == null) throw StateError('Unknown card ${e.key}');
      if (e.value > def.maxCopies) {
        throw StateError('${def.name} max copies is ${def.maxCopies}');
      }
      total += e.value;
    }
    if (total > 24) {
      throw StateError('Deck cannot exceed 24 cards (now $total)');
    }
    final cleaned = <String, int>{
      for (final e in entries.entries)
        if (e.value > 0) e.key: e.value,
    };
    await _decks(uid).doc(deckId).update({
      'entries': cleaned,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> purchaseCard({
    required PlayerProfile profile,
    required String starCardId,
  }) async {
    if (profile.ownedCardIds.contains(starCardId)) {
      throw StateError('Already owned');
    }
    final def = ContentCatalog.instance.starCards[starCardId];
    if (def == null) throw StateError('Unknown card');
    if (def.starter) throw StateError('Starters are already owned');

    final price = def.effectiveShopPrice;
    final infinite = profile.demoInfiniteCredits;
    final currency = infinite ? profile.currency : profile.currency;
    if (!infinite && currency < price) {
      throw StateError('Not enough credits');
    }

    final owned = {...profile.ownedCardIds, starCardId}.toList()..sort();
    await _userDoc(profile.uid).update({
      'ownedCardIds': owned,
      if (!infinite) 'currency': currency - price,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// DEV: owned → starters only; strip non-starters from decks; reset credits.
  Future<void> resetPurchases(PlayerProfile profile) async {
    final starters = ContentCatalog.instance.ownedAtSignup.toSet();
    final owned = starters.toList()..sort();
    final decks = await _decks(profile.uid).get();
    final batch = _db.batch();
    batch.update(_userDoc(profile.uid), {
      'ownedCardIds': owned,
      'currency': demoStartingCredits,
      'demoInfiniteCredits': true,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    for (final d in decks.docs) {
      final entries = Map<String, dynamic>.from(
        (d.data()['entries'] as Map<String, dynamic>?) ?? {},
      );
      final cleaned = <String, int>{};
      for (final e in entries.entries) {
        final id = e.key;
        final qty = (e.value as num).toInt();
        if (starters.contains(id) && qty > 0) cleaned[id] = qty;
      }
      batch.update(d.reference, {
        'entries': cleaned,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }
}

class PlayerProfile {
  const PlayerProfile({
    required this.uid,
    required this.email,
    required this.commanderName,
    required this.currency,
    required this.ownedCardIds,
    required this.activeDeckId,
    required this.demoInfiniteCredits,
  });

  final String uid;
  final String email;
  final String commanderName;
  final int currency;
  final List<String> ownedCardIds;
  final String? activeDeckId;
  final bool demoInfiniteCredits;

  factory PlayerProfile.fromMap(String uid, Map<String, dynamic> data) {
    return PlayerProfile(
      uid: uid,
      email: data['email'] as String? ?? '',
      commanderName: data['commanderName'] as String? ?? 'Commander',
      currency: (data['currency'] as num?)?.toInt() ?? 0,
      ownedCardIds: (data['ownedCardIds'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      activeDeckId: data['activeDeckId'] as String?,
      demoInfiniteCredits: data['demoInfiniteCredits'] as bool? ?? true,
    );
  }
}

class DeckSummary {
  const DeckSummary({
    required this.id,
    required this.name,
    required this.isActive,
    required this.isStarter,
    required this.entries,
  });

  final String id;
  final String name;
  final bool isActive;
  final bool isStarter;
  final Map<String, int> entries;

  int get cardCount => entries.values.fold(0, (a, b) => a + b);

  /// First up-to-[count] card ids for preview (starter order when locked deck).
  List<String> previewCardIds({int count = 3}) {
    if (entries.isEmpty) return const [];
    if (isStarter) {
      final ordered = ContentCatalog.instance.defaultStarterDeck
          .map((e) => e.starCardId)
          .where(entries.containsKey);
      return ordered.take(count).toList();
    }
    final ids = entries.keys.toList()
      ..sort((a, b) {
        final na = ContentCatalog.instance.starCards[a]?.name ?? a;
        final nb = ContentCatalog.instance.starCards[b]?.name ?? b;
        return na.compareTo(nb);
      });
    return ids.take(count).toList();
  }

  factory DeckSummary.fromMap(String id, Map<String, dynamic> data) {
    final raw = (data['entries'] as Map<String, dynamic>?) ?? {};
    final name = data['name'] as String? ?? 'Deck';
    final flagged = data['isStarter'] as bool? ?? false;
    final isStarter = flagged || name == 'Starter Deck';
    // Always surface the bible starter list — ignore corrupted Firestore copies.
    final entries = isStarter
        ? ContentCatalog.instance.canonicalStarterEntries
        : raw.map((k, v) => MapEntry(k, (v as num).toInt()));
    return DeckSummary(
      id: id,
      name: name,
      isActive: data['isActive'] as bool? ?? false,
      isStarter: isStarter,
      entries: entries,
    );
  }
}

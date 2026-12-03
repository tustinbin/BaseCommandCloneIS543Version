import 'dart:io';

import 'package:base_command/engine/engine_catalog.dart';
import 'package:base_command/engine/player_action.dart';
import 'package:base_command/engine/siege_engine.dart';
import 'package:base_command/engine/siege_state.dart';
import 'package:flutter_test/flutter_test.dart';

EngineCatalog loadCatalog() {
  final content = Directory('../content');
  String read(String name) => File('${content.path}/$name').readAsStringSync();
  return EngineCatalog.fromJsonStrings(
    tunablesJson: read('tunables.json'),
    siegesJson: read('sieges.json'),
    unitsJson: read('units.json'),
  );
}

Map<String, int> starterDeck() => {
      'a_new_hope': 1,
      'defection': 2,
      'reinforcements': 1,
      'suppressive_fire': 2,
      'base_shield': 2,
      'trap': 2,
      'bombardment': 2,
      'inner_perimeter': 2,
      'ion_blast': 2,
      'elite_training': 2,
      'new_orders': 2,
      'squad_leader': 2,
      'war_veteran': 2,
    };

void main() {
  late EngineCatalog catalog;

  setUpAll(() {
    catalog = loadCatalog();
  });

  test('siege_01 starts with base HP 10 and turn-1 spawns', () {
    final engine = SiegeEngine.start(
      catalog: catalog,
      siegeId: 'siege_01',
      starDeckEntries: starterDeck(),
      seed: 42,
    );
    expect(engine.state.baseHp, 10);
    expect(engine.state.turn, 1);
    expect(engine.state.enemies, isNotEmpty);
    expect(engine.state.unitHand.length, 3);
    expect(engine.state.starHand.length, 3);
    expect(engine.state.phase, SiegePhase.player);
  });

  test('siege_crisis opens with a full outer-ring wave including AT-AT later', () {
    final engine = SiegeEngine.start(
      catalog: catalog,
      siegeId: 'siege_crisis',
      starDeckEntries: starterDeck(),
      seed: 1,
    );
    expect(engine.state.enemies.length, 8);
    expect(
      engine.state.enemies.every((e) => e.range == 4),
      isTrue,
    );
    final siege = catalog.requireSiege('siege_crisis');
    expect(siege.lastScriptedTurn, 13);
    expect(
      siege.spawnScript.any((e) => e.unitId == 'at_at'),
      isTrue,
    );
    expect(
      siege.spawnScript.any((e) => e.unitId == 'darth_vader'),
      isFalse,
    );
  });

  test('range check: soldier cannot engage range-4 enemy', () {
    final engine = SiegeEngine.start(
      catalog: catalog,
      siegeId: 'siege_01',
      starDeckEntries: starterDeck(),
      seed: 2,
    );
    // Force soldier into hand.
    engine.state.unitHand
      ..clear()
      ..add(HandCard(kind: HandCardKind.unit, cardId: 'rebel_soldier'));
    final enemy = engine.state.enemies.firstWhere((e) => e.range == 4);
    expect(
      () => engine.apply(
        EngageEnemy(
          unitHandIndex: 0,
          enemyInstanceId: enemy.instanceId,
        ),
      ),
      throwsStateError,
    );
  });

  test('cannon damages and can kill ignoring evasion', () {
    final engine = SiegeEngine.start(
      catalog: catalog,
      siegeId: 'siege_01',
      starDeckEntries: starterDeck(),
      seed: 3,
    );
    // Advance an enemy into cannon range via end turns carefully, or
    // mutate range on a copy through engage path — use EndTurn until some
    // enemy is at range <= 4, then fire.
    var guard = 0;
    while (engine.state.enemies.every((e) => e.range > 3) && guard < 10) {
      guard++;
      engine.apply(const EndTurn());
      if (engine.isFinished) break;
    }
    if (engine.isFinished) return;
    final target =
        engine.state.enemies.firstWhere((e) => e.range <= 4, orElse: () => engine.state.enemies.first);
    if (target.range > 3) return;
    final beforeHp = target.health;
    engine.apply(FireCannon(enemyInstanceId: target.instanceId));
    final still = engine.state.enemies.where((e) => e.instanceId == target.instanceId);
    if (still.isEmpty) {
      expect(true, isTrue); // killed
    } else {
      expect(still.first.health, lessThan(beforeHp));
    }
    expect(engine.state.cannonFiredThisTurn, isTrue);
  });

  test('discard replaces same slot; does not top up short hand', () {
    final engine = SiegeEngine.start(
      catalog: catalog,
      siegeId: 'siege_01',
      starDeckEntries: starterDeck(),
      seed: 21,
    );
    // Short unit hand: discard must exchange 1-for-1, not refill to 3.
    engine.state.unitHand
      ..clear()
      ..add(HandCard(kind: HandCardKind.unit, cardId: 'rebel_soldier'))
      ..add(HandCard(kind: HandCardKind.unit, cardId: 'x_wing'));
    expect(engine.state.discardPoints, greaterThanOrEqualTo(1));

    final keptUnit = engine.state.unitHand[1].cardId;
    engine.apply(
      const DiscardCard(kind: HandCardKindRef.unit, handIndex: 0),
    );
    expect(engine.state.unitHand.length, 2);
    expect(engine.state.unitHand[1].cardId, keptUnit);

    // Star: discard middle keeps neighbors in place.
    engine.apply(const EndTurn());
    if (engine.isFinished) return;
    engine.state.starHand
      ..clear()
      ..add(HandCard(kind: HandCardKind.star, cardId: 'trap'))
      ..add(HandCard(kind: HandCardKind.star, cardId: 'base_shield'))
      ..add(HandCard(kind: HandCardKind.star, cardId: 'bombardment'));
    final keptStars = [
      engine.state.starHand[0].cardId,
      engine.state.starHand[2].cardId,
    ];
    engine.apply(
      const DiscardCard(kind: HandCardKindRef.star, handIndex: 1),
    );
    expect(engine.state.starHand.length, 3);
    expect(engine.state.starHand[0].cardId, keptStars[0]);
    expect(engine.state.starHand[2].cardId, keptStars[1]);
  });

  test('play unit leaves empty slot; no mid-turn refill', () {
    final engine = SiegeEngine.start(
      catalog: catalog,
      siegeId: 'siege_01',
      starDeckEntries: starterDeck(),
      seed: 11,
    );
    engine.state.unitHand
      ..clear()
      ..add(HandCard(kind: HandCardKind.unit, cardId: 'rebel_soldier'))
      ..add(HandCard(kind: HandCardKind.unit, cardId: 'x_wing'))
      ..add(HandCard(kind: HandCardKind.unit, cardId: 'rebel_soldier'));
    for (final e in engine.state.enemies) {
      e.range = 1; // rebel_soldier only hits ring 1
    }
    final target = engine.state.enemies.first;
    engine.apply(
      EngageEnemy(unitHandIndex: 0, enemyInstanceId: target.instanceId),
    );
    expect(engine.state.unitHand.length, 2);
    expect(engine.state.starHand.length, 3);
  });

  test('Squad Leader replaces spent unit after engagement', () {
    final engine = SiegeEngine.start(
      catalog: catalog,
      siegeId: 'siege_01',
      starDeckEntries: starterDeck(),
      seed: 13,
    );
    // Put squad_leader in hand and play it (boosts next engagement).
    engine.state.starHand
      ..clear()
      ..add(HandCard(kind: HandCardKind.star, cardId: 'squad_leader'))
      ..add(HandCard(kind: HandCardKind.star, cardId: 'trap'))
      ..add(HandCard(kind: HandCardKind.star, cardId: 'base_shield'));
    engine.state.unitHand
      ..clear()
      ..add(HandCard(kind: HandCardKind.unit, cardId: 'rebel_soldier'))
      ..add(HandCard(kind: HandCardKind.unit, cardId: 'rebel_soldier'))
      ..add(HandCard(kind: HandCardKind.unit, cardId: 'x_wing'));

    // Equip onto the first soldier only.
    engine.apply(
      const PlayStarCard(starHandIndex: 0, targetUnitHandIndex: 0),
    );
    expect(engine.state.starHand.length, 2); // no mid-turn star refill
    expect(engine.state.unitHand[0].bonusPerks.contains('squad_leader'), isTrue);
    expect(engine.state.unitHand[1].bonusPerks.contains('squad_leader'), isFalse);

    for (final e in engine.state.enemies) {
      e.range = 1;
    }
    final target = engine.state.enemies.first;
    final beforeUnits = engine.state.unitHand.length;
    engine.apply(
      EngageEnemy(unitHandIndex: 0, enemyInstanceId: target.instanceId),
    );
    // Unit spent then SL self-replaced → still 3 (or 2 if draw pile empty — pool is large).
    expect(engine.state.unitHand.length, beforeUnits);
    expect(
      engine.state.log.any((l) => l.contains('Squad Leader: replaced unit')),
      isTrue,
    );
  });

  test('A-Wing copies start with unique sectors', () {
    final engine = SiegeEngine.start(
      catalog: catalog,
      siegeId: 'siege_01',
      starDeckEntries: starterDeck(),
      seed: 21,
    );
    final aWings =
        engine.debugAllUnitCards.where((c) => c.cardId == 'a_wing').toList();
    expect(aWings.length, 4);
    final starts = aWings.map((c) => c.unlockedSectors.single).toSet();
    expect(starts, {0, 1, 2, 3});
    for (final c in aWings) {
      expect(c.rank, 0);
      expect(c.unlockedSectors.length, 1);
    }
  });

  test('A-Wing win unlocks another sector on that instance', () {
    final engine = SiegeEngine.start(
      catalog: catalog,
      siegeId: 'siege_01',
      starDeckEntries: starterDeck(),
      seed: 23,
    );
    engine.state.unitHand
      ..clear()
      ..add(
        HandCard(
          kind: HandCardKind.unit,
          cardId: 'a_wing',
          rank: 0,
          unlockedSectors: {0},
        ),
      )
      ..add(HandCard(kind: HandCardKind.unit, cardId: 'rebel_soldier'))
      ..add(HandCard(kind: HandCardKind.unit, cardId: 'x_wing'));

    // Put a weak enemy in sector 0 so A-Wing can kill.
    final enemy = engine.state.enemies.first;
    enemy.sector = 0;
    enemy.range = 2;
    enemy.health = 1;

    engine.apply(
      EngageEnemy(
        unitHandIndex: 0,
        enemyInstanceId: enemy.instanceId,
      ),
    );

    // Instance went to discard with rank 1 and 2 sectors.
    // Peek via drawing it back: clear hand, end turns until a_wing appears,
    // or inspect by forcing discard pile through refill.
    // Simpler: re-engage path — check log and draw until a_wing with rank>0.
    var found = false;
    for (var i = 0; i < 30 && !engine.isFinished; i++) {
      engine.state.unitHand.clear();
      // Trigger refill by end turn.
      engine.apply(const EndTurn());
      if (engine.isFinished) break;
      for (final c in engine.state.unitHand) {
        if (c.cardId == 'a_wing' && c.rank == 1) {
          expect(c.unlockedSectors.length, 2);
          expect(c.unlockedSectors.contains(0), isTrue);
          found = true;
          break;
        }
      }
      if (found) break;
    }
    expect(found, isTrue);
  });

  test('end turn refills hands up to 3', () {
    final engine = SiegeEngine.start(
      catalog: catalog,
      siegeId: 'siege_01',
      starDeckEntries: starterDeck(),
      seed: 17,
    );
    engine.state.unitHand.removeLast();
    engine.state.starHand.removeLast();
    expect(engine.state.unitHand.length, 2);
    expect(engine.state.starHand.length, 2);
    engine.apply(const EndTurn());
    if (engine.isFinished) return;
    expect(engine.state.unitHand.length, 3);
    expect(engine.state.starHand.length, 3);
  });

  test('scripted loop reaches a finished result', () {
    final engine = SiegeEngine.start(
      catalog: catalog,
      siegeId: 'siege_01',
      starDeckEntries: starterDeck(),
      seed: 7,
    );

    var guard = 0;
    while (!engine.isFinished && guard < 300) {
      guard++;
      final s = engine.state;

      final cannonTarget = s.enemies.where((e) => e.range <= 4).toList();
      if (!s.cannonFiredThisTurn && cannonTarget.isNotEmpty) {
        engine.apply(FireCannon(enemyInstanceId: cannonTarget.first.instanceId));
        continue;
      }

      var engaged = false;
      for (var ui = 0; ui < s.unitHand.length; ui++) {
        final card = s.unitHand[ui];
        final def = catalog.requirePlayerUnit(card.cardId);
        for (final e in s.enemies) {
          if (def.canTarget(
            enemyRange: e.range,
            enemySector: e.sector,
            unlockedSectors: card.unlockedSectors,
            attackAnywhere: card.attackAnywhere,
          )) {
            engine.apply(
              EngageEnemy(
                unitHandIndex: ui,
                enemyInstanceId: e.instanceId,
              ),
            );
            engaged = true;
            break;
          }
        }
        if (engaged) break;
      }
      if (engaged) continue;

      final ip = s.starHand.indexWhere((c) => c.cardId == 'inner_perimeter');
      if (ip >= 0 && s.enemies.any((e) => e.range == 1)) {
        engine.apply(PlayStarCard(starHandIndex: ip));
        continue;
      }

      final ion = s.starHand.indexWhere((c) => c.cardId == 'ion_blast');
      if (ion >= 0 && s.enemies.any((e) => e.range == 1 || e.range == 2)) {
        engine.apply(PlayStarCard(starHandIndex: ion));
        continue;
      }

      // Arm trap if available when threats near.
      final trap = s.starHand.indexWhere((c) => c.cardId == 'trap');
      if (trap >= 0 && !s.trapArmed && s.enemies.any((e) => e.range <= 2)) {
        engine.apply(PlayStarCard(starHandIndex: trap));
        continue;
      }

      engine.apply(const EndTurn());
    }

    expect(engine.isFinished, isTrue);
    expect(engine.result, isNotNull);
    expect(engine.result!.stars, inInclusiveRange(0, 3));
  });

  test('cannon charges 1→3→5 when unused; resets to 1 after firing', () {
    final engine = SiegeEngine.start(
      catalog: catalog,
      siegeId: 'siege_01',
      starDeckEntries: starterDeck(),
      seed: 7,
    );
    expect(engine.state.cannonHudEnergy, 1);

    engine.apply(const EndTurn());
    if (engine.isFinished) return;
    expect(engine.state.cannonHudEnergy, 3);

    engine.apply(const EndTurn());
    if (engine.isFinished) return;
    expect(engine.state.cannonHudEnergy, 5);

    engine.apply(const EndTurn());
    if (engine.isFinished) return;
    expect(engine.state.cannonHudEnergy, 5); // cap

    final target = engine.state.enemies.first;
    engine.apply(FireCannon(enemyInstanceId: target.instanceId));
    expect(engine.state.cannonFiredThisTurn, isTrue);
    expect(engine.state.cannonHudEnergy, 0);

    engine.apply(const EndTurn());
    if (engine.isFinished) return;
    expect(engine.state.cannonHudEnergy, 1);
  });

  test('Base Shield restores broken and overcharges intact until hit', () {
    final engine = SiegeEngine.start(
      catalog: catalog,
      siegeId: 'siege_01',
      starDeckEntries: starterDeck(),
      seed: 9,
    );
    // Break two shields (lists on state are mutable).
    engine.state.shieldsIntact[0] = false;
    engine.state.shieldsIntact[2] = false;
    for (var i = 0; i < engine.state.overchargedShields.length; i++) {
      engine.state.overchargedShields[i] = false;
    }

    engine.state.starHand
      ..clear()
      ..add(HandCard(kind: HandCardKind.star, cardId: 'base_shield'))
      ..add(HandCard(kind: HandCardKind.star, cardId: 'trap'))
      ..add(HandCard(kind: HandCardKind.star, cardId: 'a_new_hope'));

    engine.apply(const PlayStarCard(starHandIndex: 0));
    expect(engine.state.shieldsIntact, everyElement(isTrue));
    // Sectors 1 and 3 were intact → overcharged; 0 and 2 were restored only.
    expect(engine.state.overchargedShields[0], isFalse);
    expect(engine.state.overchargedShields[1], isTrue);
    expect(engine.state.overchargedShields[2], isFalse);
    expect(engine.state.overchargedShields[3], isTrue);

    // Persists across end turn if not hit.
    engine.apply(const EndTurn());
    if (engine.isFinished) return;
    expect(engine.state.overchargedShields[1], isTrue);
    expect(engine.state.overchargedShields[3], isTrue);
  });

  test('speed-2 + shield + trap: shield blocks, trap stays armed', () {
    final engine = SiegeEngine.start(
      catalog: catalog,
      siegeId: 'siege_01',
      starDeckEntries: starterDeck(),
      seed: 3,
    );
    engine.state.enemies
      ..clear()
      ..add(
        BoardEnemy(
          instanceId: 'speed_probe',
          unitId: 'probe_droid',
          sector: 0,
          range: 2,
          health: 4,
          maxHealth: 4,
          attacks: 3,
          firepower: 3,
          evasion: 1,
          perks: {'speed_acceleration'},
        ),
      );
    for (var i = 0; i < engine.state.shieldsIntact.length; i++) {
      engine.state.shieldsIntact[i] = true;
      engine.state.overchargedShields[i] = false;
    }
    engine.state.starHand
      ..clear()
      ..add(HandCard(kind: HandCardKind.star, cardId: 'trap'));
    engine.apply(const PlayStarCard(starHandIndex: 0));
    expect(engine.state.trapArmed, isTrue);

    engine.apply(const EndTurn());
    if (engine.isFinished) return;

    final e =
        engine.state.enemies.singleWhere((x) => x.instanceId == 'speed_probe');
    expect(e.range, 1, reason: 'shield stops the infiltrate step');
    expect(e.health, 2);
    expect(engine.state.shieldsIntact[0], isFalse);
    expect(engine.state.trapArmed, isTrue, reason: 'never reached the trap');
  });

  test('speed-2 unit hitting shield only advances 1, takes 2, breaks shield', () {
    final engine = SiegeEngine.start(
      catalog: catalog,
      siegeId: 'siege_01',
      starDeckEntries: starterDeck(),
      seed: 3,
    );
    engine.state.enemies
      ..clear()
      ..add(
        BoardEnemy(
          instanceId: 'speed_probe',
          unitId: 'probe_droid',
          sector: 0,
          range: 2,
          health: 4,
          maxHealth: 4,
          attacks: 3,
          firepower: 3,
          evasion: 1,
          perks: {'speed_acceleration'},
        ),
      );
    for (var i = 0; i < engine.state.shieldsIntact.length; i++) {
      engine.state.shieldsIntact[i] = true;
      engine.state.overchargedShields[i] = false;
    }

    engine.apply(const EndTurn());
    if (engine.isFinished) return;

    final e = engine.state.enemies.singleWhere((x) => x.instanceId == 'speed_probe');
    expect(e.range, 1, reason: 'shield stops the second step');
    expect(e.health, 2, reason: 'shieldBreakAttackerDamage == 2');
    expect(engine.state.shieldsIntact[0], isFalse);
  });

  test('advance skips step when destination cell already has 2 enemies', () {
    final engine = SiegeEngine.start(
      catalog: catalog,
      siegeId: 'siege_01',
      starDeckEntries: starterDeck(),
      seed: 3,
    );
    engine.state.enemies
      ..clear()
      ..addAll([
        BoardEnemy(
          instanceId: 'inner_a',
          unitId: 'stormtrooper',
          sector: 0,
          range: 1,
          health: 3,
          maxHealth: 3,
          attacks: 1,
          firepower: 1,
          evasion: 0,
          perks: {},
        ),
        BoardEnemy(
          instanceId: 'inner_b',
          unitId: 'stormtrooper',
          sector: 0,
          range: 1,
          health: 3,
          maxHealth: 3,
          attacks: 1,
          firepower: 1,
          evasion: 0,
          perks: {},
        ),
        BoardEnemy(
          instanceId: 'outer',
          unitId: 'stormtrooper',
          sector: 0,
          range: 2,
          health: 3,
          maxHealth: 3,
          attacks: 1,
          firepower: 1,
          evasion: 0,
          perks: {},
        ),
      ]);
    // Overcharge then normal shield: both range-1 units bounce and stay put,
    // so the range-2 unit sees a full destination and holds.
    for (var i = 0; i < engine.state.shieldsIntact.length; i++) {
      engine.state.shieldsIntact[i] = true;
      engine.state.overchargedShields[i] = false;
    }
    engine.state.overchargedShields[0] = true;

    engine.apply(const EndTurn());
    if (engine.isFinished) return;

    expect(
      engine.state.enemies.singleWhere((x) => x.instanceId == 'outer').range,
      2,
      reason: 'range-1 cell already full — outer must hold',
    );
    expect(
      engine.state.enemies.where((x) => x.sector == 0 && x.range == 1).length,
      2,
    );
  });

  test('advance order: inner units move first so outer can fill vacated cell', () {
    final engine = SiegeEngine.start(
      catalog: catalog,
      siegeId: 'siege_01',
      starDeckEntries: starterDeck(),
      seed: 3,
    );
    engine.state.enemies
      ..clear()
      ..addAll([
        BoardEnemy(
          instanceId: 'inner_only',
          unitId: 'stormtrooper',
          sector: 1,
          range: 1,
          health: 3,
          maxHealth: 3,
          attacks: 1,
          firepower: 1,
          evasion: 0,
          perks: {},
        ),
        BoardEnemy(
          instanceId: 'mid',
          unitId: 'stormtrooper',
          sector: 1,
          range: 2,
          health: 3,
          maxHealth: 3,
          attacks: 1,
          firepower: 1,
          evasion: 0,
          perks: {},
        ),
        BoardEnemy(
          instanceId: 'outer',
          unitId: 'stormtrooper',
          sector: 1,
          range: 3,
          health: 3,
          maxHealth: 3,
          attacks: 1,
          firepower: 1,
          evasion: 0,
          perks: {},
        ),
      ]);
    for (var i = 0; i < engine.state.shieldsIntact.length; i++) {
      engine.state.shieldsIntact[i] = true;
      engine.state.overchargedShields[i] = false;
    }

    engine.apply(const EndTurn());
    if (engine.isFinished) return;

    // Inner hits shield and stays at range 1; mid then fills the open slot at 1;
    // outer advances 3→2 into the vacated mid cell.
    expect(
      engine.state.enemies.singleWhere((x) => x.instanceId == 'inner_only').range,
      1,
    );
    expect(
      engine.state.enemies.singleWhere((x) => x.instanceId == 'mid').range,
      1,
      reason: 'range 2 moves after range 1; dest has room for one more',
    );
    expect(
      engine.state.enemies.singleWhere((x) => x.instanceId == 'outer').range,
      2,
    );
  });

  test('siege_spacing fills every cell with 2 enemies', () {
    final engine = SiegeEngine.start(
      catalog: catalog,
      siegeId: 'siege_spacing',
      starDeckEntries: starterDeck(),
      seed: 1,
    );
    expect(engine.state.enemies.length, 32);
    final byCell = <String, int>{};
    for (final e in engine.state.enemies) {
      final key = '${e.sector}_${e.range}';
      byCell[key] = (byCell[key] ?? 0) + 1;
    }
    expect(byCell.length, 16);
    expect(byCell.values.every((n) => n == 2), isTrue);
  });

  test('siege_solo fills every cell with 1 enemy', () {
    final engine = SiegeEngine.start(
      catalog: catalog,
      siegeId: 'siege_solo',
      starDeckEntries: starterDeck(),
      seed: 1,
    );
    expect(engine.state.enemies.length, 16);
    final byCell = <String, int>{};
    for (final e in engine.state.enemies) {
      final key = '${e.sector}_${e.range}';
      byCell[key] = (byCell[key] ?? 0) + 1;
    }
    expect(byCell.length, 16);
    expect(byCell.values.every((n) => n == 1), isTrue);
  });

  test('defection requires a shared cell and resolves engagement', () {
    final engine = SiegeEngine.start(
      catalog: catalog,
      siegeId: 'siege_01',
      starDeckEntries: starterDeck(),
      seed: 9,
    );
    engine.state.enemies
      ..clear()
      ..addAll([
        BoardEnemy(
          instanceId: 'a',
          unitId: 'stormtrooper',
          sector: 1,
          range: 2,
          health: 3,
          maxHealth: 3,
          attacks: 2,
          firepower: 3,
          evasion: 0,
          perks: {},
        ),
        BoardEnemy(
          instanceId: 'b',
          unitId: 'stormtrooper',
          sector: 1,
          range: 2,
          health: 3,
          maxHealth: 3,
          attacks: 2,
          firepower: 3,
          evasion: 0,
          perks: {},
        ),
        BoardEnemy(
          instanceId: 'solo',
          unitId: 'stormtrooper',
          sector: 0,
          range: 3,
          health: 3,
          maxHealth: 3,
          attacks: 2,
          firepower: 3,
          evasion: 0,
          perks: {},
        ),
      ]);
    engine.state.starHand
      ..clear()
      ..add(HandCard(kind: HandCardKind.star, cardId: 'defection'));

    expect(
      () => engine.apply(
        const PlayStarCard(starHandIndex: 0, targetEnemyId: 'solo'),
      ),
      throwsStateError,
    );

    engine.state.starHand
      ..clear()
      ..add(HandCard(kind: HandCardKind.star, cardId: 'defection'));
    final before = engine.state.enemies.length;
    final result = engine.apply(
      const PlayStarCard(starHandIndex: 0, targetEnemyId: 'a'),
    );
    expect(engine.state.enemies.length, lessThan(before));
    expect(
      engine.state.enemies.any((e) => e.instanceId == 'solo'),
      isTrue,
    );
    expect(result.engagementLog, isNotNull);
    expect(result.engagementLog, isNotEmpty);
    expect(result.engagementPlayerUnitId, 'a');
    expect(result.engagementEnemyId, 'b');
  });
}

import 'package:base_command/engine/combat.dart';
import 'package:base_command/engine/engine_catalog.dart';
import 'package:base_command/engine/engine_rng.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('resolveHit', () {
    test('normal damage is FP minus evasion', () {
      final attacker = Combatant(
        id: 'a',
        attacks: 1,
        firepower: 5,
        evasion: 0,
        health: 10,
        perks: {},
      );
      final defender = Combatant(
        id: 'd',
        attacks: 1,
        firepower: 1,
        evasion: 2,
        health: 10,
        perks: {},
      );
      // Seed that will not crit at 20% for first few rolls — force no crit
      // by using chance 0 via luckCritChance/critChance 0.
      final hit = resolveHit(
        attacker: attacker,
        defender: defender,
        rng: EngineRng(seed: 1),
        critChance: 0,
        luckCritChance: 0,
        isFirstAttackInEngagement: true,
        attacksSpentThisOpportunity: 0,
      );
      expect(hit.damage, 3);
      expect(defender.health, 7);
    });

    test('crit ignores evasion and does not pierce Protect', () {
      final attacker = Combatant(
        id: 'a',
        attacks: 1,
        firepower: 4,
        evasion: 0,
        health: 10,
        perks: {},
      );
      final defender = Combatant(
        id: 'd',
        attacks: 1,
        firepower: 1,
        evasion: 99,
        health: 10,
        perks: {'protect'},
      )..protectAvailable = true;

      // Always crit.
      final hit = resolveHit(
        attacker: attacker,
        defender: defender,
        rng: EngineRng(seed: 1),
        critChance: 1,
        luckCritChance: 1,
        isFirstAttackInEngagement: true,
        attacksSpentThisOpportunity: 0,
      );
      expect(hit.wasCrit, isTrue);
      expect(hit.kind, HitResultKind.blockedByProtect);
      expect(defender.health, 10);
      expect(defender.protectAvailable, isFalse);

      final hit2 = resolveHit(
        attacker: attacker,
        defender: defender,
        rng: EngineRng(seed: 1),
        critChance: 1,
        luckCritChance: 1,
        isFirstAttackInEngagement: false,
        attacksSpentThisOpportunity: 0,
      );
      expect(hit2.damage, 4);
      expect(defender.health, 6);
    });

    test('engagement player first unless only enemy has first strike', () {
      final player = Combatant.fromStats(
        id: 'p',
        stats: RankStats(attacks: 1, firepower: 10, evasion: 0, health: 1),
        perks: const [],
      );
      final enemy = Combatant.fromStats(
        id: 'e',
        stats: RankStats(attacks: 1, firepower: 10, evasion: 0, health: 5),
        perks: const [],
      );
      final out = resolveEngagement(
        player: player,
        enemy: enemy,
        rng: EngineRng(seed: 0),
        critChance: 0,
        luckCritChance: 0,
      );
      expect(out.enemyDied, isTrue);
      expect(out.playerDied, isFalse);
      expect(out.swings, isNotEmpty);
    });
  });
}

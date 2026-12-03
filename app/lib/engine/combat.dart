import 'engine_catalog.dart';
import 'engine_rng.dart';

class Combatant {
  Combatant({
    required this.id,
    required this.attacks,
    required this.firepower,
    required this.evasion,
    required this.health,
    required this.perks,
    this.shieldLayers = 0,
    this.protectAvailable = false,
  });

  final String id;
  int attacks;
  int firepower;
  int evasion;
  int health;
  final Set<String> perks;
  int shieldLayers;
  bool protectAvailable;

  bool get isAlive => health > 0;

  factory Combatant.fromStats({
    required String id,
    required RankStats stats,
    required Iterable<String> perks,
    int shieldLayers = 0,
  }) {
    final perkSet = perks.toSet();
    return Combatant(
      id: id,
      attacks: stats.attacks,
      firepower: stats.firepower,
      evasion: stats.evasion,
      health: stats.health,
      perks: perkSet,
      shieldLayers: shieldLayers,
    )..protectAvailable = perkSet.contains('protect');
  }
}

enum HitResultKind { damage, blockedByShield, blockedByProtect, zeroDamage }

class HitResult {
  HitResult({
    required this.kind,
    required this.damage,
    required this.wasCrit,
  });

  final HitResultKind kind;
  final int damage;
  final bool wasCrit;
}

/// One swing in an engagement, for UI blaster-exchange animation.
class EngagementSwing {
  EngagementSwing({
    required this.attackerIsPlayer,
    required this.kind,
    required this.damage,
    required this.wasCrit,
    required this.attackerHpAfter,
    required this.defenderHpAfter,
  });

  final bool attackerIsPlayer;
  final HitResultKind kind;
  final int damage;
  final bool wasCrit;
  final int attackerHpAfter;
  final int defenderHpAfter;
}

/// Resolves one attack swing. Crit / evasion / Protect / shield layers.
HitResult resolveHit({
  required Combatant attacker,
  required Combatant defender,
  required EngineRng rng,
  required double critChance,
  required double luckCritChance,
  required bool isFirstAttackInEngagement,
  required int attacksSpentThisOpportunity,
}) {
  final hasLuck = attacker.perks.contains('luck');
  final critP = hasLuck ? luckCritChance : critChance;
  final wasCrit = rng.chance(critP);

  var ignoreEvasion = wasCrit;
  if (isFirstAttackInEngagement &&
      attacksSpentThisOpportunity == 0 &&
      attacker.perks.contains('heavy_weapons')) {
    ignoreEvasion = true;
  }

  final raw = ignoreEvasion
      ? attacker.firepower
      : (attacker.firepower - defender.evasion);
  final damage = raw < 0 ? 0 : raw;

  if (damage <= 0) {
    return HitResult(
      kind: HitResultKind.zeroDamage,
      damage: 0,
      wasCrit: wasCrit,
    );
  }

  if (defender.shieldLayers > 0) {
    defender.shieldLayers -= 1;
    return HitResult(
      kind: HitResultKind.blockedByShield,
      damage: 0,
      wasCrit: wasCrit,
    );
  }

  // Crit does not pierce Protect (ADR-0003).
  if (defender.protectAvailable) {
    defender.protectAvailable = false;
    return HitResult(
      kind: HitResultKind.blockedByProtect,
      damage: 0,
      wasCrit: wasCrit,
    );
  }

  defender.health -= damage;
  if (defender.perks.contains('rage')) {
    defender.firepower += 1;
  }
  return HitResult(
    kind: HitResultKind.damage,
    damage: damage,
    wasCrit: wasCrit,
  );
}

class EngagementOutcome {
  EngagementOutcome({
    required this.playerWon,
    required this.enemyWon,
    required this.playerDied,
    required this.enemyDied,
    required this.swings,
  });

  final bool playerWon;
  final bool enemyWon;
  final bool playerDied;
  final bool enemyDied;
  final List<EngagementSwing> swings;
}

/// Alternate attacks until one dies or both exhaust attacks.
EngagementOutcome resolveEngagement({
  required Combatant player,
  required Combatant enemy,
  required EngineRng rng,
  required double critChance,
  required double luckCritChance,
}) {
  final playerFirstStrike = player.perks.contains('first_strike');
  final enemyFirstStrike = enemy.perks.contains('first_strike');
  var playerTurn = !(enemyFirstStrike && !playerFirstStrike);

  var playerAttacksLeft = player.attacks;
  var enemyAttacksLeft = enemy.attacks;
  var playerFirstSwingDone = false;
  var enemyFirstSwingDone = false;
  final swings = <EngagementSwing>[];

  while (player.isAlive &&
      enemy.isAlive &&
      (playerAttacksLeft > 0 || enemyAttacksLeft > 0)) {
    if (playerTurn && playerAttacksLeft > 0) {
      final overload =
          player.perks.contains('overload') && !playerFirstSwingDone;
      final n = overload ? playerAttacksLeft : 1;
      for (var i = 0; i < n && player.isAlive && enemy.isAlive; i++) {
        final hit = resolveHit(
          attacker: player,
          defender: enemy,
          rng: rng,
          critChance: critChance,
          luckCritChance: luckCritChance,
          isFirstAttackInEngagement: !playerFirstSwingDone,
          attacksSpentThisOpportunity: i,
        );
        swings.add(
          EngagementSwing(
            attackerIsPlayer: true,
            kind: hit.kind,
            damage: hit.damage,
            wasCrit: hit.wasCrit,
            attackerHpAfter: player.health,
            defenderHpAfter: enemy.health,
          ),
        );
        playerAttacksLeft -= 1;
      }
      playerFirstSwingDone = true;
    } else if (!playerTurn && enemyAttacksLeft > 0) {
      final overload =
          enemy.perks.contains('overload') && !enemyFirstSwingDone;
      final n = overload ? enemyAttacksLeft : 1;
      for (var i = 0; i < n && player.isAlive && enemy.isAlive; i++) {
        final hit = resolveHit(
          attacker: enemy,
          defender: player,
          rng: rng,
          critChance: critChance,
          luckCritChance: luckCritChance,
          isFirstAttackInEngagement: !enemyFirstSwingDone,
          attacksSpentThisOpportunity: i,
        );
        swings.add(
          EngagementSwing(
            attackerIsPlayer: false,
            kind: hit.kind,
            damage: hit.damage,
            wasCrit: hit.wasCrit,
            attackerHpAfter: enemy.health,
            defenderHpAfter: player.health,
          ),
        );
        enemyAttacksLeft -= 1;
      }
      enemyFirstSwingDone = true;
    }
    playerTurn = !playerTurn;
  }

  final enemyDied = !enemy.isAlive;
  final playerDied = !player.isAlive;
  return EngagementOutcome(
    playerWon: enemyDied && !playerDied,
    enemyWon: playerDied && !enemyDied,
    playerDied: playerDied,
    enemyDied: enemyDied,
    swings: swings,
  );
}

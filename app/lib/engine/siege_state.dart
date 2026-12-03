import 'combat.dart';

enum SiegePhase { player, finished }

enum HandCardKind { unit, star }

class HandCard {
  HandCard({
    required this.kind,
    required this.cardId,
    this.rank = 0,
    Set<int>? unlockedSectors,
    this.extraAttacks = 0,
    this.attackAnywhere = false,
    Set<String>? bonusPerks,
  })  : unlockedSectors = unlockedSectors ?? <int>{},
        bonusPerks = bonusPerks ?? <String>{};

  final HandCardKind kind;
  final String cardId;

  /// Per-instance rank (0–3). Persists through discard/redraw.
  final int rank;

  /// A-Wing (zone_unlock): board sectors this instance may attack.
  final Set<int> unlockedSectors;

  /// Equip-star boosts attached to this specific hand card.
  final int extraAttacks;
  final bool attackAnywhere;
  final Set<String> bonusPerks;

  bool get hasBoost =>
      extraAttacks != 0 || attackAnywhere || bonusPerks.isNotEmpty;

  HandCard copyWith({
    int? rank,
    Set<int>? unlockedSectors,
    int? extraAttacks,
    bool? attackAnywhere,
    Set<String>? bonusPerks,
  }) {
    return HandCard(
      kind: kind,
      cardId: cardId,
      rank: rank ?? this.rank,
      unlockedSectors: unlockedSectors ?? this.unlockedSectors,
      extraAttacks: extraAttacks ?? this.extraAttacks,
      attackAnywhere: attackAnywhere ?? this.attackAnywhere,
      bonusPerks: bonusPerks ?? this.bonusPerks,
    );
  }

  HandCard withBoost({
    int? extraAttacks,
    bool? attackAnywhere,
    Set<String>? bonusPerks,
  }) {
    return copyWith(
      extraAttacks: extraAttacks ?? this.extraAttacks,
      attackAnywhere: attackAnywhere ?? this.attackAnywhere,
      bonusPerks: bonusPerks ?? this.bonusPerks,
    );
  }

  /// Keep identity/rank/zones; drop equip boosts (e.g. after engage).
  HandCard stripBoosts() {
    return HandCard(
      kind: kind,
      cardId: cardId,
      rank: rank,
      unlockedSectors: {...unlockedSectors},
    );
  }
}

class BoardEnemy {
  BoardEnemy({
    required this.instanceId,
    required this.unitId,
    required this.sector,
    required this.range,
    required this.health,
    required this.maxHealth,
    required this.attacks,
    required this.firepower,
    required this.evasion,
    required this.perks,
    this.shieldLayers = 0,
    this.protectAvailable = false,
  });

  final String instanceId;
  final String unitId;
  int sector;
  int range;
  int health;
  final int maxHealth;
  final int attacks;
  final int firepower;
  final int evasion;
  final Set<String> perks;
  int shieldLayers;
  bool protectAvailable;

  bool get isAlive => health > 0 && range >= 0;

  BoardEnemy copy() {
    return BoardEnemy(
      instanceId: instanceId,
      unitId: unitId,
      sector: sector,
      range: range,
      health: health,
      maxHealth: maxHealth,
      attacks: attacks,
      firepower: firepower,
      evasion: evasion,
      perks: {...perks},
      shieldLayers: shieldLayers,
      protectAvailable: protectAvailable,
    );
  }
}

class SiegeState {
  SiegeState({
    required this.siegeId,
    required this.turn,
    required this.phase,
    required this.baseHp,
    required this.shieldsIntact,
    required this.overchargedShields,
    required this.cannonEnergy,
    required this.cannonFiredThisTurn,
    required this.discardPoints,
    required this.unitHand,
    required this.starHand,
    required this.enemies,
    required this.skipNextSpawn,
    required this.trapArmed,
    required this.log,
    this.score = 0,
    this.multiplier = 1.0,
    this.starsEarned = 0,
  });

  final String siegeId;
  final int turn;
  final SiegePhase phase;
  final int baseHp;
  final List<bool> shieldsIntact; // length 4, index = sector
  final List<bool> overchargedShields;
  final int cannonEnergy;
  final bool cannonFiredThisTurn;
  final int discardPoints;
  final List<HandCard> unitHand;
  final List<HandCard> starHand;
  final List<BoardEnemy> enemies;
  final bool skipNextSpawn;
  final bool trapArmed;
  final List<String> log;
  /// Live HUD score (kill points only until finalize).
  final int score;
  final double multiplier;
  final int starsEarned;

  bool get isFinished => phase == SiegePhase.finished;

  /// Displayed cannon digit: 0 after firing this turn.
  int get cannonHudEnergy => cannonFiredThisTurn ? 0 : cannonEnergy;

  SiegeState copyWith({
    int? turn,
    SiegePhase? phase,
    int? baseHp,
    List<bool>? shieldsIntact,
    List<bool>? overchargedShields,
    int? cannonEnergy,
    bool? cannonFiredThisTurn,
    int? discardPoints,
    List<HandCard>? unitHand,
    List<HandCard>? starHand,
    List<BoardEnemy>? enemies,
    bool? skipNextSpawn,
    bool? trapArmed,
    List<String>? log,
    int? score,
    double? multiplier,
    int? starsEarned,
  }) {
    return SiegeState(
      siegeId: siegeId,
      turn: turn ?? this.turn,
      phase: phase ?? this.phase,
      baseHp: baseHp ?? this.baseHp,
      shieldsIntact: shieldsIntact ?? List<bool>.from(this.shieldsIntact),
      overchargedShields:
          overchargedShields ?? List<bool>.from(this.overchargedShields),
      cannonEnergy: cannonEnergy ?? this.cannonEnergy,
      cannonFiredThisTurn: cannonFiredThisTurn ?? this.cannonFiredThisTurn,
      discardPoints: discardPoints ?? this.discardPoints,
      unitHand: unitHand ?? List<HandCard>.from(this.unitHand),
      starHand: starHand ?? List<HandCard>.from(this.starHand),
      enemies: enemies ?? this.enemies.map((e) => e.copy()).toList(),
      skipNextSpawn: skipNextSpawn ?? this.skipNextSpawn,
      trapArmed: trapArmed ?? this.trapArmed,
      log: log ?? List<String>.from(this.log),
      score: score ?? this.score,
      multiplier: multiplier ?? this.multiplier,
      starsEarned: starsEarned ?? this.starsEarned,
    );
  }
}

/// Rank-up toast payload after a kill (UI).
class RankUpInfo {
  RankUpInfo({
    required this.unitId,
    required this.unitName,
    required this.newRank,
    required this.healthDelta,
    this.sectorsGained = 0,
  });

  final String unitId;
  final String unitName;
  final int newRank;
  /// Max-HP gain from old rank → new rank (0 if none).
  final int healthDelta;
  /// A-Wing zone unlocks from this rank-up step (0 for other units).
  final int sectorsGained;
}

/// Result of [SiegeEngine.apply] — includes optional engagement log for UI.
class ApplyResult {
  ApplyResult({
    required this.state,
    this.engagementLog,
    this.engagementPlayerUnitId,
    this.engagementEnemyId,
    this.rankUp,
  });

  final SiegeState state;
  final List<EngagementSwing>? engagementLog;
  final String? engagementPlayerUnitId;
  final String? engagementEnemyId;
  final RankUpInfo? rankUp;
}

class SiegeResult {
  SiegeResult({
    required this.won,
    required this.score,
    required this.stars,
    required this.kills,
    required this.remainingBaseHp,
  });

  final bool won;
  final int score;
  final int stars;
  final int kills;
  final int remainingBaseHp;
}

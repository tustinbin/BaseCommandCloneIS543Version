import 'dart:convert';

/// Parsed bible content needed by [SiegeEngine] (no Flutter dependency).
class EngineCatalog {
  EngineCatalog({
    required this.tunables,
    required this.sieges,
    required this.playerUnits,
    required this.enemyUnits,
  });

  final Tunables tunables;
  final Map<String, SiegeDef> sieges;
  final Map<String, PlayerUnitDef> playerUnits;
  final Map<String, EnemyUnitDef> enemyUnits;

  factory EngineCatalog.fromJsonStrings({
    required String tunablesJson,
    required String siegesJson,
    required String unitsJson,
  }) {
    final tunables = Tunables.fromJson(
      jsonDecode(tunablesJson) as Map<String, dynamic>,
    );
    final siegesRoot = jsonDecode(siegesJson) as Map<String, dynamic>;
    final sieges = <String, SiegeDef>{};
    for (final raw in (siegesRoot['sieges'] as List<dynamic>)) {
      final def = SiegeDef.fromJson(raw as Map<String, dynamic>);
      sieges[def.id] = def;
    }

    final unitsRoot = jsonDecode(unitsJson) as Map<String, dynamic>;
    final playerUnits = <String, PlayerUnitDef>{};
    for (final raw in (unitsRoot['playerRegular'] as List<dynamic>)) {
      final def = PlayerUnitDef.fromJson(raw as Map<String, dynamic>);
      playerUnits[def.id] = def;
    }
    final enemyUnits = <String, EnemyUnitDef>{};
    for (final raw in (unitsRoot['enemyRegular'] as List<dynamic>)) {
      final def = EnemyUnitDef.fromJson(raw as Map<String, dynamic>);
      enemyUnits[def.id] = def;
    }

    return EngineCatalog(
      tunables: tunables,
      sieges: sieges,
      playerUnits: playerUnits,
      enemyUnits: enemyUnits,
    );
  }

  SiegeDef requireSiege(String id) {
    final s = sieges[id];
    if (s == null) throw StateError('Unknown siege: $id');
    return s;
  }

  PlayerUnitDef requirePlayerUnit(String id) {
    final u = playerUnits[id];
    if (u == null) throw StateError('Unknown player unit: $id');
    return u;
  }

  EnemyUnitDef requireEnemyUnit(String id) {
    final u = enemyUnits[id];
    if (u == null) throw StateError('Unknown enemy unit: $id');
    return u;
  }
}

class Tunables {
  Tunables({
    required this.baseHealth,
    required this.directionalShields,
    required this.shieldBreakAttackerDamage,
    required this.overchargeAttackerDamage,
    required this.cannonMaxRange,
    required this.cannonEnergyCycle,
    required this.drawUnit,
    required this.drawStar,
    required this.discardPointsPerTurn,
    required this.discardPointsMax,
    required this.critChance,
    required this.luckCritChance,
    required this.maxUnitsPerCoordinate,
  });

  final int baseHealth;
  final int directionalShields;
  final int shieldBreakAttackerDamage;
  final int overchargeAttackerDamage;
  final int cannonMaxRange;
  final List<int> cannonEnergyCycle;
  final int drawUnit;
  final int drawStar;
  final int discardPointsPerTurn;
  final int discardPointsMax;
  final double critChance;
  final double luckCritChance;
  final int maxUnitsPerCoordinate;

  factory Tunables.fromJson(Map<String, dynamic> json) {
    final base = json['base'] as Map<String, dynamic>;
    final hand = json['hand'] as Map<String, dynamic>;
    final combat = json['combat'] as Map<String, dynamic>;
    final board = json['board'] as Map<String, dynamic>;
    return Tunables(
      baseHealth: (base['health'] as num).toInt(),
      directionalShields: (base['directionalShields'] as num).toInt(),
      shieldBreakAttackerDamage:
          (base['shieldBreakAttackerDamage'] as num).toInt(),
      overchargeAttackerDamage:
          (base['overchargeAttackerDamage'] as num).toInt(),
      cannonMaxRange: (base['cannonMaxRange'] as num).toInt(),
      cannonEnergyCycle: (base['cannonEnergyCycle'] as List<dynamic>)
          .map((e) => (e as num).toInt())
          .toList(),
      drawUnit: (hand['drawUnit'] as num).toInt(),
      drawStar: (hand['drawStar'] as num).toInt(),
      discardPointsPerTurn: (hand['discardPointsPerTurn'] as num).toInt(),
      discardPointsMax: (hand['discardPointsMax'] as num).toInt(),
      critChance: (combat['critChance'] as num).toDouble(),
      luckCritChance: (combat['luckCritChance'] as num).toDouble(),
      maxUnitsPerCoordinate: (board['maxUnitsPerCoordinate'] as num).toInt(),
    );
  }
}

class SiegeDef {
  SiegeDef({
    required this.id,
    required this.name,
    required this.starScoreThresholds,
    required this.unitPool,
    required this.spawnScript,
    required this.lastScriptedTurn,
  });

  final String id;
  final String name;
  final Map<int, int> starScoreThresholds;
  final List<String> unitPool;
  final List<SpawnEvent> spawnScript;
  final int lastScriptedTurn;

  factory SiegeDef.fromJson(Map<String, dynamic> json) {
    final thresholdsRaw =
        json['starScoreThresholds'] as Map<String, dynamic>;
    return SiegeDef(
      id: json['id'] as String,
      name: json['name'] as String? ?? json['id'] as String,
      starScoreThresholds: {
        for (final e in thresholdsRaw.entries)
          int.parse(e.key): (e.value as num).toInt(),
      },
      unitPool: (json['unitPool'] as List<dynamic>).cast<String>(),
      spawnScript: (json['spawnScript'] as List<dynamic>)
          .map((e) => SpawnEvent.fromJson(e as Map<String, dynamic>))
          .toList(),
      lastScriptedTurn: (json['lastScriptedTurn'] as num).toInt(),
    );
  }
}

class SpawnEvent {
  SpawnEvent({
    required this.turn,
    required this.unitId,
    required this.sector,
    required this.range,
    required this.perks,
  });

  final int turn;
  final String unitId;
  final int sector;
  final int range;
  final List<String> perks;

  factory SpawnEvent.fromJson(Map<String, dynamic> json) {
    return SpawnEvent(
      turn: (json['turn'] as num).toInt(),
      unitId: json['unitId'] as String,
      sector: (json['sector'] as num).toInt(),
      range: (json['range'] as num).toInt(),
      perks: (json['perks'] as List<dynamic>?)?.cast<String>() ?? const [],
    );
  }
}

class RankStats {
  RankStats({
    required this.attacks,
    required this.firepower,
    required this.evasion,
    required this.health,
  });

  final int attacks;
  final int firepower;
  final int evasion;
  final int health;

  factory RankStats.fromJson(Map<String, dynamic> json) {
    return RankStats(
      attacks: (json['attacks'] as num).toInt(),
      firepower: (json['firepower'] as num).toInt(),
      evasion: (json['evasion'] as num).toInt(),
      health: (json['health'] as num).toInt(),
    );
  }
}

class PlayerUnitDef {
  PlayerUnitDef({
    required this.id,
    required this.name,
    required this.rangeKind,
    required this.rings,
    required this.ranks,
  });

  final String id;
  final String name;
  final String rangeKind;
  final List<int> rings;
  final Map<int, RankStats> ranks;

  factory PlayerUnitDef.fromJson(Map<String, dynamic> json) {
    final range = json['range'] as Map<String, dynamic>;
    final kind = range['kind'] as String? ?? 'fixed';
    final rings = kind == 'fixed'
        ? (range['rings'] as List<dynamic>).map((e) => (e as num).toInt()).toList()
        : const <int>[1, 2, 3, 4];
    final ranks = <int, RankStats>{};
    for (final raw in (json['ranks'] as List<dynamic>)) {
      final m = raw as Map<String, dynamic>;
      ranks[(m['rank'] as num).toInt()] = RankStats.fromJson(m);
    }
    return PlayerUnitDef(
      id: json['id'] as String,
      name: json['name'] as String? ?? json['id'] as String,
      rangeKind: kind,
      rings: rings,
      ranks: ranks,
    );
  }

  RankStats statsAt(int rank) {
    final r = rank.clamp(0, 3);
    return ranks[r] ?? ranks[0]!;
  }

  bool get isZoneUnlock => rangeKind == 'zone_unlock';

  /// Fixed-ring units: [enemyRange] must be in [rings].
  /// Zone-unlock (A-Wing): [enemySector] must be in [unlockedSectors] (any range).
  bool canTarget({
    required int enemyRange,
    required int enemySector,
    required Set<int> unlockedSectors,
    bool attackAnywhere = false,
  }) {
    if (attackAnywhere) return true;
    if (isZoneUnlock) return unlockedSectors.contains(enemySector);
    return rings.contains(enemyRange);
  }
}

class EnemyUnitDef {
  EnemyUnitDef({
    required this.id,
    required this.name,
    required this.rank0,
    required this.defaultPerks,
  });

  final String id;
  final String name;
  final RankStats rank0;
  final List<String> defaultPerks;

  factory EnemyUnitDef.fromJson(Map<String, dynamic> json) {
    return EnemyUnitDef(
      id: json['id'] as String,
      name: json['name'] as String? ?? json['id'] as String,
      rank0: RankStats.fromJson(json['rank0'] as Map<String, dynamic>),
      defaultPerks:
          (json['perks'] as List<dynamic>?)?.cast<String>() ?? const [],
    );
  }
}

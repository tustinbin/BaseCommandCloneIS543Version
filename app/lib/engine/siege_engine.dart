import 'combat.dart';
import 'effects.dart';
import 'engine_catalog.dart';
import 'engine_rng.dart';
import 'player_action.dart';
import 'scoring.dart';
import 'siege_state.dart';

/// Pure siege run — no Firebase / Flutter UI.
///
/// Combat model (player-confirmed): unit cards are not placed on the board.
/// Select a unit card + an enemy in range → resolve engagement → unit leaves
/// the hand (ranks up on win, rank resets on loss).
class SiegeEngine {
  SiegeEngine._({
    required EngineCatalog catalog,
    required SiegeDef siege,
    required EngineRng rng,
    required ScoringTracker scoring,
    required SiegeState state,
    required List<HandCard> unitDraw,
    required List<HandCard> unitDiscard,
    required List<String> starDraw,
    required List<String> starDiscard,
    required int nextEnemyId,
    required int cannonCycleIndex,
  })  : _catalog = catalog,
        _siege = siege,
        _rng = rng,
        _scoring = scoring,
        _state = state,
        _unitDraw = unitDraw,
        _unitDiscard = unitDiscard,
        _starDraw = starDraw,
        _starDiscard = starDiscard,
        _nextEnemyId = nextEnemyId,
        _cannonCycleIndex = cannonCycleIndex;

  final EngineCatalog _catalog;
  final SiegeDef _siege;
  final EngineRng _rng;
  final ScoringTracker _scoring;

  SiegeState _state;
  final List<HandCard> _unitDraw;
  final List<HandCard> _unitDiscard;
  final List<String> _starDraw;
  final List<String> _starDiscard;
  int _nextEnemyId;
  int _cannonCycleIndex;

  SiegeState get state => _state;
  SiegeResult? get result => _result;
  SiegeResult? _result;

  bool get isFinished => _state.isFinished;

  /// Test seam: all unit card instances currently in draw, discard, or hand.
  List<HandCard> get debugAllUnitCards => [
        ..._unitDraw,
        ..._unitDiscard,
        ..._state.unitHand,
      ];

  /// [starDeckEntries] map of starCardId → quantity (must sum to 24 for legal play).
  factory SiegeEngine.start({
    required EngineCatalog catalog,
    required String siegeId,
    required Map<String, int> starDeckEntries,
    int? seed,
  }) {
    final siege = catalog.requireSiege(siegeId);
    final rng = EngineRng(seed: seed);
    final tunables = catalog.tunables;

    final starCards = <String>[];
    for (final e in starDeckEntries.entries) {
      for (var i = 0; i < e.value; i++) {
        starCards.add(e.key);
      }
    }
    rng.shuffle(starCards);

    final unitPool = List<String>.from(siege.unitPool);
    // 4× pool copies so cards can cycle. A-Wings get unique starting sectors.
    final aWingStarts = <int>[0, 1, 2, 3];
    rng.shuffle(aWingStarts);
    var aWingSlot = 0;
    final unitCards = <HandCard>[];
    for (var i = 0; i < 4; i++) {
      for (final id in unitPool) {
        if (id == 'a_wing') {
          unitCards.add(
            HandCard(
              kind: HandCardKind.unit,
              cardId: id,
              rank: 0,
              unlockedSectors: {aWingStarts[aWingSlot++ % 4]},
            ),
          );
        } else {
          unitCards.add(HandCard(kind: HandCardKind.unit, cardId: id));
        }
      }
    }
    rng.shuffle(unitCards);

    final engine = SiegeEngine._(
      catalog: catalog,
      siege: siege,
      rng: rng,
      scoring: ScoringTracker(),
      state: SiegeState(
        siegeId: siegeId,
        turn: 1,
        phase: SiegePhase.player,
        baseHp: tunables.baseHealth,
        shieldsIntact: List<bool>.filled(tunables.directionalShields, true),
        overchargedShields:
            List<bool>.filled(tunables.directionalShields, false),
        cannonEnergy: tunables.cannonEnergyCycle.first,
        cannonFiredThisTurn: false,
        discardPoints: 0,
        unitHand: const [],
        starHand: const [],
        enemies: const [],
        skipNextSpawn: false,
        trapArmed: false,
        log: const [],
      ),
      unitDraw: unitCards,
      unitDiscard: [],
      starDraw: starCards,
      starDiscard: [],
      nextEnemyId: 1,
      cannonCycleIndex: 0,
    );

    engine._beginTurn(isFirst: true);
    return engine;
  }

  /// Apply a player action. Throws [StateError] if illegal or siege finished.
  ApplyResult apply(PlayerAction action) {
    if (_state.isFinished) {
      throw StateError('Siege already finished');
    }

    List<EngagementSwing>? log;
    String? playerUnitId;
    String? enemyId;
    RankUpInfo? rankUp;

    switch (action) {
      case DiscardCard(:final kind, :final handIndex):
        _discard(kind, handIndex);
      case EngageEnemy(:final unitHandIndex, :final enemyInstanceId):
        final eng = _engage(unitHandIndex, enemyInstanceId);
        log = eng.swings;
        playerUnitId = eng.playerUnitId;
        enemyId = eng.enemyId;
        rankUp = eng.rankUp;
      case PlayStarCard():
        final star = _playStar(action);
        log = star.swings;
        playerUnitId = star.sideAId;
        enemyId = star.sideBId;
      case FireCannon(:final enemyInstanceId):
        _fireCannon(enemyInstanceId);
      case EndTurn():
        _endTurn();
    }

    _syncHudScore();
    return ApplyResult(
      state: _state,
      engagementLog: log,
      engagementPlayerUnitId: playerUnitId,
      engagementEnemyId: enemyId,
      rankUp: rankUp,
    );
  }

  void _syncHudScore() {
    _state = _state.copyWith(
      score: _scoring.score,
      multiplier: _scoring.multiplier,
      starsEarned: _scoring.starsFor(
        _scoring.score,
        _siege.starScoreThresholds,
      ),
    );
  }

  void _discard(HandCardKindRef kind, int handIndex) {
    if (_state.discardPoints <= 0) {
      throw StateError('No discard points');
    }
    if (kind == HandCardKindRef.unit) {
      if (handIndex < 0 || handIndex >= _state.unitHand.length) {
        throw StateError('Bad unit hand index');
      }
      final card = _state.unitHand[handIndex];
      _unitDiscard.add(card.stripBoosts());
      // Exchange in-place: exactly one draw into the same slot (no shift, no top-up).
      _replaceUnitSlot(handIndex);
    } else {
      if (handIndex < 0 || handIndex >= _state.starHand.length) {
        throw StateError('Bad star hand index');
      }
      final card = _state.starHand[handIndex];
      _starDiscard.add(card.cardId);
      _replaceStarSlot(handIndex);
    }
    _state = _state.copyWith(
      discardPoints: _state.discardPoints - 1,
      unitHand: _state.unitHand,
      starHand: _state.starHand,
      log: [..._state.log, 'Discarded ${kind.name} card'],
    );
  }

  ({
    List<EngagementSwing> swings,
    String playerUnitId,
    String enemyId,
    RankUpInfo? rankUp,
  }) _engage(int unitHandIndex, String enemyInstanceId) {
    if (unitHandIndex < 0 || unitHandIndex >= _state.unitHand.length) {
      throw StateError('Bad unit hand index');
    }
    final handCard = _state.unitHand[unitHandIndex];
    final unitDef = _catalog.requirePlayerUnit(handCard.cardId);
    BoardEnemy? enemy;
    for (final e in _state.enemies) {
      if (e.instanceId == enemyInstanceId) {
        enemy = e;
        break;
      }
    }
    if (enemy == null || !enemy.isAlive) {
      throw StateError('Enemy not found');
    }

    final rank = handCard.rank;
    var stats = unitDef.statsAt(rank);
    final playerPerks = <String>{...handCard.bonusPerks};
    if (handCard.extraAttacks != 0) {
      stats = RankStats(
        attacks: stats.attacks + handCard.extraAttacks,
        firepower: stats.firepower,
        evasion: stats.evasion,
        health: stats.health,
      );
    }

    final attackAnywhere = handCard.attackAnywhere;
    if (!unitDef.canTarget(
      enemyRange: enemy.range,
      enemySector: enemy.sector,
      unlockedSectors: handCard.unlockedSectors,
      attackAnywhere: attackAnywhere,
    )) {
      throw StateError(
        '${unitDef.id} cannot engage enemy at '
        'sector ${enemy.sector} range ${enemy.range}',
      );
    }

    final player = Combatant.fromStats(
      id: handCard.cardId,
      stats: stats,
      perks: playerPerks,
    );

    final enemyCombatant = Combatant(
      id: enemy.instanceId,
      attacks: enemy.attacks,
      firepower: enemy.firepower,
      evasion: enemy.evasion,
      health: enemy.health,
      perks: {...enemy.perks},
      shieldLayers: enemy.shieldLayers,
    )..protectAvailable = enemy.protectAvailable;

    final outcome = resolveEngagement(
      player: player,
      enemy: enemyCombatant,
      rng: _rng,
      critChance: _catalog.tunables.critChance,
      luckCritChance: _catalog.tunables.luckCritChance,
    );

    // Spend leaves a hole until turn refill — unless Squad Leader fills same slot.
    _state.unitHand.removeAt(unitHandIndex);

    final enemies = _state.enemies.map((e) => e.copy()).toList();
    final idx = enemies.indexWhere((e) => e.instanceId == enemyInstanceId);
    final log = List<String>.from(_state.log);

    HandCard discarded;
    RankUpInfo? rankUp;
    if (outcome.enemyDied) {
      enemies.removeAt(idx);
      _scoring.onEnemyKill();
      final oldRank = handCard.rank;
      final oldSectors = handCard.unlockedSectors.length;
      discarded = _rankUpInstance(handCard.stripBoosts());
      log.add('${handCard.cardId} defeated ${enemy.unitId}');
      if (discarded.rank > oldRank) {
        final beforeHp = unitDef.statsAt(oldRank).health;
        final afterHp = unitDef.statsAt(discarded.rank).health;
        rankUp = RankUpInfo(
          unitId: handCard.cardId,
          unitName: unitDef.name,
          newRank: discarded.rank,
          healthDelta: afterHp - beforeHp,
          sectorsGained:
              discarded.unlockedSectors.length - oldSectors,
        );
      }
    } else {
      final surviving = enemies[idx];
      surviving.health = enemyCombatant.health;
      surviving.shieldLayers = enemyCombatant.shieldLayers;
      surviving.protectAvailable = enemyCombatant.protectAvailable;
      surviving.perks
        ..clear()
        ..addAll(enemyCombatant.perks);
      if (outcome.playerDied) {
        _scoring.onAllyDeath();
        discarded = _resetInstanceOnLoss(handCard.stripBoosts());
        log.add('${handCard.cardId} lost to ${enemy.unitId}');
      } else {
        discarded = handCard.stripBoosts();
        log.add('${handCard.cardId} stalemate vs ${enemy.unitId}');
      }
    }
    _unitDiscard.add(discarded);

    // Squad Leader: self-replace into the vacated index (no append/shift).
    if (playerPerks.contains('squad_leader')) {
      final drawn = _drawOneUnit();
      if (drawn != null) {
        final insertAt = unitHandIndex.clamp(0, _state.unitHand.length);
        _state.unitHand.insert(insertAt, drawn);
        log.add('Squad Leader: replaced unit card');
      }
    }

    _state = _state.copyWith(
      unitHand: _state.unitHand,
      starHand: _state.starHand,
      enemies: enemies,
      log: log,
    );
    // No mid-turn refill — empty slot stays until turn-start (unless SL above).
    _checkLose();
    return (
      swings: outcome.swings,
      playerUnitId: handCard.cardId,
      enemyId: enemyInstanceId,
      rankUp: rankUp,
    );
  }

  /// Win: +1 rank; A-Wing unlocks one more random remaining sector (all at 3).
  HandCard _rankUpInstance(HandCard card) {
    final newRank = (card.rank + 1).clamp(0, 3);
    if (card.cardId != 'a_wing') {
      return card.copyWith(rank: newRank);
    }
    if (newRank >= 3) {
      return card.copyWith(
        rank: 3,
        unlockedSectors: {0, 1, 2, 3},
      );
    }
    final sectors = {...card.unlockedSectors};
    final locked = [0, 1, 2, 3].where((s) => !sectors.contains(s)).toList();
    if (locked.isNotEmpty) {
      _rng.shuffle(locked);
      sectors.add(locked.first);
    }
    return card.copyWith(rank: newRank, unlockedSectors: sectors);
  }

  /// Loss: rank 0; A-Wing gets a fresh random single sector.
  HandCard _resetInstanceOnLoss(HandCard card) {
    if (card.cardId != 'a_wing') {
      return card.copyWith(rank: 0, unlockedSectors: <int>{});
    }
    return card.copyWith(
      rank: 0,
      unlockedSectors: {_rng.nextInt(4)},
    );
  }

  ({
    List<EngagementSwing>? swings,
    String? sideAId,
    String? sideBId,
  }) _playStar(PlayStarCard action) {
    if (action.starHandIndex < 0 ||
        action.starHandIndex >= _state.starHand.length) {
      throw StateError('Bad star hand index');
    }
    final card = _state.starHand[action.starHandIndex];
    final mut = SiegeEngineMut(this);
    final ok = applyStarEffect(cardId: card.cardId, action: action, mut: mut);
    if (!ok) {
      throw StateError('Cannot play ${card.cardId}');
    }
    // Remove spent card first so self-replace draws see the hole.
    _state.starHand.removeAt(action.starHandIndex);
    _starDiscard.add(card.cardId);
    if (card.cardId == 'scout_binoculars') {
      final id = _drawOneStar();
      if (id != null) {
        final insertAt =
            action.starHandIndex.clamp(0, _state.starHand.length);
        _state.starHand.insert(
          insertAt,
          HandCard(kind: HandCardKind.star, cardId: id),
        );
        mut.log('Scout Binoculars: replaced star card');
      }
    }
    mut.commit();
    // No mid-turn refill to 3 — empty slot stays until turn-start.
    _state = _state.copyWith(
      starHand: _state.starHand,
      unitHand: _state.unitHand,
    );
    return (
      swings: mut.engagementSwings,
      sideAId: mut.engagementSideAId,
      sideBId: mut.engagementSideBId,
    );
  }

  void _fireCannon(String enemyInstanceId) {
    if (_state.cannonFiredThisTurn) {
      throw StateError('Cannon already fired this turn');
    }
    BoardEnemy? enemy;
    for (final e in _state.enemies) {
      if (e.instanceId == enemyInstanceId) {
        enemy = e.copy();
        break;
      }
    }
    if (enemy == null) throw StateError('Enemy not found');
    if (enemy.range > _catalog.tunables.cannonMaxRange) {
      throw StateError('Enemy out of cannon range');
    }

    final damage = _state.cannonEnergy;
    // Cannon ignores evasion; can strip Protect.
    if (enemy.protectAvailable) {
      enemy.protectAvailable = false;
    } else if (enemy.shieldLayers > 0) {
      enemy.shieldLayers -= 1;
    } else {
      enemy.health -= damage;
    }

    final enemies = _state.enemies.map((e) => e.copy()).toList();
    final idx = enemies.indexWhere((e) => e.instanceId == enemyInstanceId);
    if (enemy.health <= 0) {
      enemies.removeAt(idx);
      _scoring.onEnemyKill();
    } else {
      enemies[idx] = enemy;
    }

    // Fired → HUD 0 this turn; charge restarts at 1 on the following turn.
    _state = _state.copyWith(
      enemies: enemies,
      cannonFiredThisTurn: true,
      cannonEnergy: 0,
      log: [..._state.log, 'Cannon fired for $damage'],
    );
  }

  void _endTurn() {
    final enemies = _state.enemies.map((e) => e.copy()).toList();
    final shields = List<bool>.from(_state.shieldsIntact);
    // Overcharge persists until hit (not cleared each turn).
    final overcharged = List<bool>.from(_state.overchargedShields);
    var baseHp = _state.baseHp;
    final log = List<String>.from(_state.log);
    var trapArmed = _state.trapArmed;

    // Advance inner→outer (range 1…4) so vacated cells free up for outer movers.
    // Max 2 per sector×range: if the next cell is full, that unit skips the step.
    final maxPerCell = _catalog.tunables.maxUnitsPerCoordinate;
    final movers = enemies.toList()
      ..sort((a, b) {
        final byRange = a.range.compareTo(b.range);
        if (byRange != 0) return byRange;
        return a.instanceId.compareTo(b.instanceId);
      });

    int countAt(int sector, int range, {String? excludingId}) {
      var n = 0;
      for (final x in enemies) {
        if (excludingId != null && x.instanceId == excludingId) continue;
        if (x.sector == sector && x.range == range) n++;
      }
      return n;
    }

    for (final moving in movers) {
      final idx = enemies.indexWhere((x) => x.instanceId == moving.instanceId);
      if (idx < 0) continue; // already removed (trap / base / death)
      final e = enemies[idx];
      final steps = e.perks.contains('speed_acceleration') ? 2 : 1;
      final ignoresNormalShield = e.perks.contains('ion_weapon');

      for (var step = 0; step < steps; step++) {
        if (e.range > 1) {
          final destRange = e.range - 1;
          if (countAt(e.sector, destRange, excludingId: e.instanceId) >=
              maxPerCell) {
            log.add(
              '${e.unitId} held at ${e.sector}/${e.range} '
              '(cell ${e.sector}/$destRange full)',
            );
            break; // remaining speed steps also cancelled
          }
          e.range = destRange;
          continue;
        }

        // At range 1: next step tries to enter the base.
        // Shields block infiltration first; trap only fires if they get past.
        final sector = e.sector;
        if (overcharged[sector]) {
          // Overcharge damages attacker; shield stays (blue). Stops further steps.
          e.health -= _catalog.tunables.overchargeAttackerDamage;
          overcharged[sector] = false;
          e.range = 1;
          log.add('Overcharged shield damaged ${e.unitId}');
          if (e.health <= 0) {
            enemies.removeWhere((x) => x.instanceId == e.instanceId);
            _scoring.onEnemyKill();
          }
          break;
        }

        if (shields[sector] && !ignoresNormalShield) {
          // Normal shield: break it, damage attacker, stop at range 1.
          shields[sector] = false;
          e.health -= _catalog.tunables.shieldBreakAttackerDamage;
          e.range = 1;
          log.add('Shield $sector broken by ${e.unitId}');
          if (e.health <= 0) {
            enemies.removeWhere((x) => x.instanceId == e.instanceId);
            _scoring.onEnemyKill();
          }
          break;
        }

        if (trapArmed) {
          enemies.removeAt(idx);
          _scoring.onEnemyKill();
          trapArmed = false;
          log.add('Trap destroyed ${e.unitId}');
          break;
        }

        // No blocking shield (or ion ignores normal) and no trap: hit base.
        baseHp -= e.firepower;
        enemies.removeWhere((x) => x.instanceId == e.instanceId);
        log.add('${e.unitId} hit base for ${e.firepower}');
        break;
      }
    }

    _state = _state.copyWith(
      enemies: enemies,
      shieldsIntact: shields,
      overchargedShields: overcharged,
      baseHp: baseHp,
      trapArmed: trapArmed,
      log: log,
    );

    if (baseHp <= 0) {
      _finish(won: false);
      return;
    }

    // Cannon: unused turns charge 1→3→5; after a shot, next turn restarts at 1.
    final cycle = _catalog.tunables.cannonEnergyCycle;
    final fired = _state.cannonFiredThisTurn;
    if (fired) {
      _cannonCycleIndex = 0;
    } else if (_cannonCycleIndex < cycle.length - 1) {
      _cannonCycleIndex++;
    }
    final nextEnergy = cycle[_cannonCycleIndex];

    final nextTurn = _state.turn + 1;
    _state = _state.copyWith(
      turn: nextTurn,
      cannonFiredThisTurn: false,
      cannonEnergy: nextEnergy,
    );

    // Spawn for this new turn (script keyed by turn number).
    _spawnForTurn(nextTurn);

    if (_checkWinAfterSpawns(nextTurn)) {
      return;
    }

    _beginTurn(isFirst: false);
  }

  void _beginTurn({required bool isFirst}) {
    final tunables = _catalog.tunables;
    var discard = _state.discardPoints;
    if (!isFirst) {
      discard =
          (discard + tunables.discardPointsPerTurn).clamp(0, tunables.discardPointsMax);
    } else {
      discard = tunables.discardPointsPerTurn.clamp(0, tunables.discardPointsMax);
    }

    _state = _state.copyWith(
      discardPoints: discard,
      cannonFiredThisTurn: false,
    );

    if (isFirst) {
      _spawnForTurn(1);
    }

    _refillUnits();
    _refillStars();
    _state = _state.copyWith(
      unitHand: _state.unitHand,
      starHand: _state.starHand,
      log: [..._state.log, 'Turn ${_state.turn} start'],
    );
  }

  void _spawnForTurn(int turn) {
    if (_state.skipNextSpawn) {
      _state = _state.copyWith(
        skipNextSpawn: false,
        log: [..._state.log, 'Spawn skipped (A New Hope)'],
      );
      return;
    }
    final events = _siege.spawnScript.where((e) => e.turn == turn);
    final enemies = _state.enemies.map((e) => e.copy()).toList();
    final log = List<String>.from(_state.log);
    for (final event in events) {
      final def = _catalog.requireEnemyUnit(event.unitId);
      final perks = {...def.defaultPerks, ...event.perks};
      final countAtCell = enemies
          .where((e) => e.sector == event.sector && e.range == event.range)
          .length;
      if (countAtCell >= _catalog.tunables.maxUnitsPerCoordinate) {
        log.add('Spawn blocked (cell full): ${event.unitId}');
        continue;
      }
      final id = 'e${_nextEnemyId++}';
      enemies.add(
        BoardEnemy(
          instanceId: id,
          unitId: event.unitId,
          sector: event.sector,
          range: event.range,
          health: def.rank0.health,
          maxHealth: def.rank0.health,
          attacks: def.rank0.attacks,
          firepower: def.rank0.firepower,
          evasion: def.rank0.evasion,
          perks: perks,
        )..protectAvailable = perks.contains('protect'),
      );
      log.add('Spawned ${event.unitId} at ${event.sector}/${event.range}');
    }
    _state = _state.copyWith(enemies: enemies, log: log);
  }

  bool _checkWinAfterSpawns(int turn) {
    if (turn <= _siege.lastScriptedTurn) return false;
    if (_state.enemies.isEmpty) {
      _finish(won: true);
      return true;
    }
    return false;
  }

  void _checkLose() {
    if (_state.baseHp <= 0) {
      _finish(won: false);
    }
  }

  void _finish({required bool won}) {
    _state = _state.copyWith(phase: SiegePhase.finished);
    _result = buildResult(
      won: won,
      scoring: _scoring,
      state: _state,
      thresholds: _siege.starScoreThresholds,
    );
    _state = _state.copyWith(
      log: [
        ..._state.log,
        won ? 'Victory score=${_result!.score}' : 'Defeat score=${_result!.score}',
      ],
    );
  }

  /// Turn-start top-up only — appends until hand size == draw cap.
  void _refillUnits() {
    while (_state.unitHand.length < _catalog.tunables.drawUnit) {
      final card = _drawOneUnit();
      if (card == null) break;
      _state.unitHand.add(card);
    }
  }

  void _refillStars() {
    while (_state.starHand.length < _catalog.tunables.drawStar) {
      final id = _drawOneStar();
      if (id == null) break;
      _state.starHand.add(HandCard(kind: HandCardKind.star, cardId: id));
    }
  }

  /// Discard exchange: put the new card in [index], or shrink if deck empty.
  void _replaceUnitSlot(int index) {
    final drawn = _drawOneUnit();
    if (drawn == null) {
      _state.unitHand.removeAt(index);
    } else {
      _state.unitHand[index] = drawn;
    }
  }

  void _replaceStarSlot(int index) {
    final id = _drawOneStar();
    if (id == null) {
      _state.starHand.removeAt(index);
    } else {
      _state.starHand[index] =
          HandCard(kind: HandCardKind.star, cardId: id);
    }
  }

  /// Self-replace / effect draws — never exceed hand cap (append).
  void _drawUnits(int n) {
    for (var i = 0; i < n; i++) {
      if (_state.unitHand.length >= _catalog.tunables.drawUnit) break;
      final card = _drawOneUnit();
      if (card == null) break;
      _state.unitHand.add(card);
    }
  }

  void _drawStars(int n) {
    for (var i = 0; i < n; i++) {
      if (_state.starHand.length >= _catalog.tunables.drawStar) break;
      final id = _drawOneStar();
      if (id == null) break;
      _state.starHand.add(HandCard(kind: HandCardKind.star, cardId: id));
    }
  }

  HandCard? _drawOneUnit() {
    if (_unitDraw.isEmpty) {
      if (_unitDiscard.isEmpty) return null;
      _unitDraw.addAll(_unitDiscard);
      _unitDiscard.clear();
      _rng.shuffle(_unitDraw);
    }
    if (_unitDraw.isEmpty) return null;
    return _unitDraw.removeLast();
  }

  String? _drawOneStar() {
    if (_starDraw.isEmpty) {
      if (_starDiscard.isEmpty) return null;
      _starDraw.addAll(_starDiscard);
      _starDiscard.clear();
      _rng.shuffle(_starDraw);
    }
    if (_starDraw.isEmpty) return null;
    return _starDraw.removeLast();
  }
}

/// Mutable view used by star-card effect handlers.
class SiegeEngineMut {
  SiegeEngineMut(this._engine);

  final SiegeEngine _engine;
  late bool skipNextSpawn = _engine._state.skipNextSpawn;
  late bool trapArmed = _engine._state.trapArmed;
  late List<BoardEnemy> enemies =
      _engine._state.enemies.map((e) => e.copy()).toList();
  final List<String> _log = [];

  /// Populated by Defection (and similar) for the battlefield duel animation.
  List<EngagementSwing>? engagementSwings;
  String? engagementSideAId;
  String? engagementSideBId;

  int get maxUnitsPerCoordinate =>
      _engine._catalog.tunables.maxUnitsPerCoordinate;

  EngineRng get rng => _engine._rng;
  double get critChance => _engine._catalog.tunables.critChance;
  double get luckCritChance => _engine._catalog.tunables.luckCritChance;

  void log(String msg) => _log.add(msg);

  BoardEnemy? enemyById(String id) {
    for (final e in enemies) {
      if (e.instanceId == id) return e;
    }
    return null;
  }

  void removeDeadEnemies({required bool creditKills}) {
    final dead = enemies.where((e) => e.health <= 0).toList();
    for (final d in dead) {
      enemies.remove(d);
      if (creditKills) _engine._scoring.onEnemyKill();
    }
  }

  void redrawAllUnitCards() {
    for (final c in _engine._state.unitHand) {
      _engine._unitDiscard.add(c.stripBoosts());
    }
    _engine._state.unitHand.clear();
    _engine._refillUnits();
  }

  /// Equip [cardId] onto the unit at [targetUnitHandIndex] only.
  bool applyUnitBoostCard(String cardId, {required int? targetUnitHandIndex}) {
    if (targetUnitHandIndex == null ||
        targetUnitHandIndex < 0 ||
        targetUnitHandIndex >= _engine._state.unitHand.length) {
      return false;
    }
    final hand = _engine._state.unitHand;
    final target = hand[targetUnitHandIndex];
    final HandCard boosted;
    switch (cardId) {
      case 'war_veteran':
        boosted = target.withBoost(extraAttacks: target.extraAttacks + 2);
      case 'elite_training':
        // Permanent rank-up on equip (A-Wing unlocks a sector too).
        boosted = _engine._rankUpInstance(target);
      case 'new_orders':
        boosted = target.withBoost(attackAnywhere: true);
      case 'squad_leader':
        boosted = target.withBoost(
          bonusPerks: {...target.bonusPerks, 'squad_leader'},
        );
      default:
        return false;
    }
    hand[targetUnitHandIndex] = boosted;
    log('$cardId equipped on ${target.cardId}');
    return true;
  }

  bool applyBaseShield() {
    final shields = List<bool>.from(_engine._state.shieldsIntact);
    final over = List<bool>.from(_engine._state.overchargedShields);
    var restored = 0;
    var overcharged = 0;
    // Empty → blue; already-intact (blue) → purple. Already purple stays.
    for (var i = 0; i < shields.length; i++) {
      if (!shields[i]) {
        shields[i] = true;
        restored++;
      } else if (!over[i]) {
        over[i] = true;
        overcharged++;
      }
    }
    log(
      'Base Shield: restored $restored, overcharged $overcharged '
      '(overcharge lasts until hit)',
    );
    _engine._state = _engine._state.copyWith(
      shieldsIntact: shields,
      overchargedShields: over,
    );
    return true;
  }

  void commit() {
    _engine._state = _engine._state.copyWith(
      skipNextSpawn: skipNextSpawn,
      trapArmed: trapArmed,
      enemies: enemies,
      unitHand: _engine._state.unitHand,
      starHand: _engine._state.starHand,
      log: [..._engine._state.log, ..._log],
    );
  }
}

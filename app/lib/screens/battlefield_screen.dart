import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../assets/art_lookup.dart';
import '../assets/asset_paths.dart';
import '../content/content_catalog.dart';
import '../engine/board_layout.dart';
import '../engine/combat.dart';
import '../engine/engine_catalog.dart';
import '../engine/engine_catalog_loader.dart';
import '../engine/player_action.dart';
import '../engine/siege_engine.dart';
import '../engine/siege_state.dart';
import '../router.dart';
import '../theme/app_theme.dart';
import '../widgets/star_card_detail_dialog.dart';
import 'siege_route_args.dart';

enum _SelectMode { idle, unit, star, cannon, inspect }

enum _MenuChoice { resume, restart, abandon }

class _StarHitFx {
  const _StarHitFx({
    required this.instanceId,
    required this.damage,
    required this.sector,
    required this.range,
    required this.unitId,
    this.banner,
  });

  final String instanceId;
  final int damage;
  final int sector;
  final int range;
  final String unitId;
  /// Optional yell above the -HP floater (e.g. trap trigger).
  final String? banner;
}

/// Playable battlefield driven by [SiegeEngine] (ticket 08).
class BattlefieldScreen extends StatefulWidget {
  const BattlefieldScreen({super.key, this.args});

  final BattlefieldArgs? args;

  @override
  State<BattlefieldScreen> createState() => _BattlefieldScreenState();
}

class _BattlefieldScreenState extends State<BattlefieldScreen>
    with TickerProviderStateMixin {
  SiegeEngine? _engine;
  EngineCatalog? _catalog;
  String? _error;
  bool _busy = false;

  _SelectMode _mode = _SelectMode.idle;
  int? _selectedHandIndex;
  List<int>? _highlightRings;
  Set<int>? _highlightUnlockedSectors;

  // On-board engagement (attacker model joins the enemy cell).
  _DuelFighter? _duelPlayer;
  _DuelFighter? _duelEnemy;
  EngagementSwing? _duelSwing;
  bool _duelVisible = false;
  int? _duelSector;
  int? _duelRange;
  Set<String> _duelHideEnemyIds = const {};
  RankUpInfo? _pendingRankUp;
  RankUpInfo? _rankUpToast;
  BoardEnemy? _inspectedEnemy;
  List<_StarHitFx> _starHits = const [];

  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    )..repeat(reverse: true);
    _boot();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    try {
      await ArtLookup.load();
      final catalog = await loadEngineCatalogFromAssets();
      final args = widget.args;
      if (args == null) {
        setState(() => _error = 'Missing siege args — start from Briefing.');
        return;
      }
      final engine = SiegeEngine.start(
        catalog: catalog,
        siegeId: args.siegeId,
        starDeckEntries: args.deckEntries,
      );
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
        _engine = engine;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  SiegeState get _s => _engine!.state;

  bool _highlightSectors = false;
  bool _cannonConfirm = false;
  bool _equipPick = false;

  void _clearSelect() {
    setState(() {
      _mode = _SelectMode.idle;
      _selectedHandIndex = null;
      _highlightRings = null;
      _highlightUnlockedSectors = null;
      _highlightSectors = false;
      _cannonConfirm = false;
      _equipPick = false;
      _inspectedEnemy = null;
    });
  }

  Future<void> _runAction(PlayerAction action) async {
    final engine = _engine;
    if (engine == null || _busy) return;
    setState(() => _busy = true);
    try {
      final beforeHp = <String, ({int hp, int sector, int range, String unitId})>{
        for (final e in engine.state.enemies)
          e.instanceId: (
            hp: e.health,
            sector: e.sector,
            range: e.range,
            unitId: e.unitId,
          ),
      };
      final result = engine.apply(action);
      _pendingRankUp = result.rankUp;
      if (result.engagementLog != null &&
          result.engagementLog!.isNotEmpty &&
          mounted &&
          _duelPlayer != null &&
          _duelEnemy != null) {
        await _playEngagement(result.engagementLog!);
      } else if ((action is PlayStarCard || action is FireCannon) &&
          mounted) {
        final hits = <_StarHitFx>[];
        for (final e in beforeHp.entries) {
          final alive = engine.state.enemies
              .where((x) => x.instanceId == e.key)
              .toList();
          final dealt = alive.isEmpty
              ? e.value.hp
              : e.value.hp - alive.first.health;
          if (dealt > 0) {
            hits.add(
              _StarHitFx(
                instanceId: e.key,
                damage: dealt,
                sector: alive.isEmpty ? e.value.sector : alive.first.sector,
                range: alive.isEmpty ? e.value.range : alive.first.range,
                unitId: e.value.unitId,
              ),
            );
          }
        }
        if (hits.isNotEmpty) {
          await _playStarHits(hits);
        }
      }
      if (_pendingRankUp != null && mounted) {
        await _showRankUpToast(_pendingRankUp!);
        _pendingRankUp = null;
      }
      if (!mounted) return;
      setState(() {});
      _clearSelect();
      if (engine.isFinished && engine.result != null) {
        Navigator.of(context).pushReplacementNamed(
          AppRoutes.results,
          arguments: ResultsArgs(result: engine.result!),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _duelVisible = false;
          _duelPlayer = null;
          _duelEnemy = null;
          _duelSwing = null;
          _duelSector = null;
          _duelRange = null;
          _duelHideEnemyIds = const {};
          _pendingRankUp = null;
          _starHits = const [];
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _playStarHits(List<_StarHitFx> hits) async {
    setState(() => _starHits = hits);
    await Future<void>.delayed(const Duration(milliseconds: 720));
    if (!mounted) return;
    setState(() => _starHits = const []);
  }

  void _prepareDefectionDuel({
    required BoardEnemy sideA,
    required BoardEnemy sideB,
  }) {
    final catalog = _catalog!;
    final aDef = catalog.requireEnemyUnit(sideA.unitId);
    final bDef = catalog.requireEnemyUnit(sideB.unitId);
    _duelSector = sideA.sector;
    _duelRange = sideA.range;
    _duelHideEnemyIds = {sideA.instanceId, sideB.instanceId};
    // Side A occupies the "player" duel slot so attackerIsPlayer swings map correctly.
    _duelPlayer = _DuelFighter(
      unitId: sideA.unitId,
      name: aDef.name,
      modelPath: ArtLookup.instance.modelFor(sideA.unitId),
      attacks: sideA.attacks,
      firepower: sideA.firepower,
      evasion: sideA.evasion,
      health: sideA.health,
      maxHealth: sideA.maxHealth,
      perks: sideA.perks.toList(),
    );
    _duelEnemy = _DuelFighter(
      unitId: sideB.unitId,
      name: bDef.name,
      modelPath: ArtLookup.instance.modelFor(sideB.unitId),
      attacks: sideB.attacks,
      firepower: sideB.firepower,
      evasion: sideB.evasion,
      health: sideB.health,
      maxHealth: sideB.maxHealth,
      perks: sideB.perks.toList(),
    );
  }

  void _prepareDuel({
    required HandCard unitCard,
    required BoardEnemy enemy,
  }) {
    final catalog = _catalog!;
    final playerUnitId = unitCard.cardId;
    final pDef = catalog.requirePlayerUnit(playerUnitId);
    final pStats = pDef.statsAt(unitCard.rank);
    final eDef = catalog.requireEnemyUnit(enemy.unitId);
    _duelSector = enemy.sector;
    _duelRange = enemy.range;
    _duelHideEnemyIds = {enemy.instanceId};
    _duelPlayer = _DuelFighter(
      unitId: playerUnitId,
      name: pDef.name,
      modelPath: ArtLookup.instance.modelFor(playerUnitId),
      attacks: pStats.attacks,
      firepower: pStats.firepower,
      evasion: pStats.evasion,
      health: pStats.health,
      maxHealth: pStats.health,
      perks: const [],
    );
    _duelEnemy = _DuelFighter(
      unitId: enemy.unitId,
      name: eDef.name,
      modelPath: ArtLookup.instance.modelFor(enemy.unitId),
      attacks: enemy.attacks,
      firepower: enemy.firepower,
      evasion: enemy.evasion,
      health: enemy.health,
      maxHealth: enemy.maxHealth,
      perks: enemy.perks.toList(),
    );
  }

  Future<void> _playEngagement(List<EngagementSwing> swings) async {
    if (!mounted) return;
    // Clear hand selection first — engage already removed the unit card, so
    // keeping a stale hand index crashes expected-damage chrome on rebuild.
    setState(() {
      _duelVisible = true;
      _duelSwing = null;
      _mode = _SelectMode.idle;
      _selectedHandIndex = null;
      _highlightRings = null;
      _highlightUnlockedSectors = null;
      _highlightSectors = false;
      _cannonConfirm = false;
      _equipPick = false;
    });
    await Future<void>.delayed(const Duration(milliseconds: 300));
    for (final swing in swings) {
      if (!mounted) return;
      final player = _duelPlayer;
      final enemy = _duelEnemy;
      if (player == null || enemy == null) break;
      if (swing.attackerIsPlayer) {
        player.health = swing.attackerHpAfter;
        enemy.health = swing.defenderHpAfter;
      } else {
        enemy.health = swing.attackerHpAfter;
        player.health = swing.defenderHpAfter;
      }
      setState(() => _duelSwing = swing);
      await Future<void>.delayed(const Duration(milliseconds: 780));
    }
    if (!mounted) return;
    await Future<void>.delayed(const Duration(milliseconds: 400));
    setState(() {
      _duelVisible = false;
      _duelSwing = null;
      _duelPlayer = null;
      _duelEnemy = null;
      _duelSector = null;
      _duelRange = null;
      _duelHideEnemyIds = const {};
    });
    final rankUp = _pendingRankUp;
    _pendingRankUp = null;
    if (rankUp != null && mounted) {
      await _showRankUpToast(rankUp);
    }
  }

  Future<void> _showRankUpToast(RankUpInfo info) async {
    if (!mounted) return;
    setState(() => _rankUpToast = info);
    await Future<void>.delayed(const Duration(milliseconds: 2200));
    if (!mounted) return;
    setState(() => _rankUpToast = null);
  }

  /// Non-crit expected damage pegs for a selected unit vs [enemy].
  int _expectedDamageVs(BoardEnemy enemy) {
    if (_mode != _SelectMode.unit || _selectedHandIndex == null) return 0;
    final i = _selectedHandIndex!;
    if (i < 0 || i >= _s.unitHand.length) return 0;
    final card = _s.unitHand[i];
    final def = _catalog!.requirePlayerUnit(card.cardId);
    if (!def.canTarget(
      enemyRange: enemy.range,
      enemySector: enemy.sector,
      unlockedSectors: card.unlockedSectors,
      attackAnywhere: card.attackAnywhere,
    )) {
      return 0;
    }
    final stats = def.statsAt(card.rank);
    final fp = stats.firepower;
    final atk = stats.attacks + card.extraAttacks;
    final perHit = math.max(0, fp - enemy.evasion);
    return math.min(enemy.health, perHit * atk);
  }

  /// Flat AoE damage preview for selected star (e.g. Inner Perimeter = 2).
  int _expectedStarDamageVs(BoardEnemy enemy) {
    if (_mode != _SelectMode.star || _selectedHandIndex == null) return 0;
    final i = _selectedHandIndex!;
    if (i < 0 || i >= _s.starHand.length) return 0;
    final id = _s.starHand[i].cardId;
    final dmg = _starAoeDamage(id);
    if (dmg <= 0) return 0;
    // Bombardment: preview every unit, then player picks a sector.
    if (id == 'bombardment') {
      return math.min(enemy.health, dmg);
    }
    final rings = _starAoeRings(id);
    if (rings == null || !rings.contains(enemy.range)) return 0;
    return math.min(enemy.health, dmg);
  }

  int _expectedCannonDamageVs(BoardEnemy enemy) {
    if (_mode != _SelectMode.cannon) return 0;
    final maxRange = _catalog?.tunables.cannonMaxRange ?? 4;
    if (enemy.range > maxRange) return 0;
    final dmg = _s.cannonHudEnergy;
    if (dmg <= 0) return 0;
    return math.min(enemy.health, dmg);
  }

  Future<void> _endTurn() async {
    final engine = _engine;
    if (engine == null || _busy) return;
    setState(() => _busy = true);
    final trapWasArmed = engine.state.trapArmed;
    final beforeHp = <String, ({int hp, int sector, int range, String unitId})>{
      for (final e in engine.state.enemies)
        e.instanceId: (
          hp: e.health,
          sector: e.sector,
          range: e.range,
          unitId: e.unitId,
        ),
    };
    try {
      engine.apply(const EndTurn());
      if (!mounted) return;
      final trapFired = trapWasArmed && !engine.state.trapArmed;
      final trapVictimIds = <String>{};
      if (trapFired) {
        // Latest trap log line only (log is append-only across the siege).
        final line = engine.state.log.reversed.firstWhere(
          (l) => l.startsWith('Trap destroyed '),
          orElse: () => '',
        );
        final unitId = line.replaceFirst('Trap destroyed ', '');
        for (final e in beforeHp.entries) {
          if (unitId.isNotEmpty &&
              e.value.unitId == unitId &&
              !engine.state.enemies.any((x) => x.instanceId == e.key)) {
            trapVictimIds.add(e.key);
          }
        }
        if (trapVictimIds.isEmpty) {
          for (final e in beforeHp.entries) {
            if (!engine.state.enemies.any((x) => x.instanceId == e.key) &&
                e.value.range <= 1) {
              trapVictimIds.add(e.key);
              break;
            }
          }
        }
      }
      // Shield / overcharge / trap → -HP + shake (trap also banners TRAP!).
      final hits = <_StarHitFx>[];
      for (final e in beforeHp.entries) {
        final alive = engine.state.enemies
            .where((x) => x.instanceId == e.key)
            .toList();
        final dealt = alive.isEmpty
            ? e.value.hp
            : e.value.hp - alive.first.health;
        if (dealt > 0) {
          hits.add(
            _StarHitFx(
              instanceId: e.key,
              damage: dealt,
              sector: alive.isEmpty ? e.value.sector : alive.first.sector,
              range: alive.isEmpty ? e.value.range : alive.first.range,
              unitId: e.value.unitId,
              banner: trapVictimIds.contains(e.key) ? 'TRAP!' : null,
            ),
          );
        }
      }
      setState(() {});
      if (hits.isNotEmpty) {
        await _playStarHits(hits);
      } else {
        await Future<void>.delayed(const Duration(milliseconds: 280));
      }
      if (!mounted) return;
      setState(() {});
      _clearSelect();
      if (engine.isFinished && engine.result != null) {
        Navigator.of(context).pushReplacementNamed(
          AppRoutes.results,
          arguments: ResultsArgs(result: engine.result!),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _onUnitTap(int index) {
    if (_busy) return;
    // Equip star → tap unit in hand.
    if (_mode == _SelectMode.star &&
        _equipPick &&
        _selectedHandIndex != null) {
      _runAction(
        PlayStarCard(
          starHandIndex: _selectedHandIndex!,
          targetUnitHandIndex: index,
        ),
      );
      return;
    }
    if (_mode == _SelectMode.unit && _selectedHandIndex == index) {
      _clearSelect();
      return;
    }
    final card = _s.unitHand[index];
    final def = _catalog!.requirePlayerUnit(card.cardId);
    setState(() {
      _mode = _SelectMode.unit;
      _selectedHandIndex = index;
      _inspectedEnemy = null;
      _highlightSectors = false;
      _cannonConfirm = false;
      _equipPick = false;
      if (card.attackAnywhere) {
        _highlightRings = [1, 2, 3, 4];
        _highlightUnlockedSectors = {0, 1, 2, 3};
      } else if (def.isZoneUnlock) {
        _highlightRings = null;
        _highlightUnlockedSectors = {...card.unlockedSectors};
      } else {
        _highlightRings = def.rings;
        _highlightUnlockedSectors = null;
      }
    });
  }

  void _onStarTap(int index) {
    if (_busy) return;
    if (_mode == _SelectMode.star && _selectedHandIndex == index) {
      _clearSelect();
      return;
    }
    final id = _s.starHand[index].cardId;
    setState(() {
      _mode = _SelectMode.star;
      _selectedHandIndex = index;
      _inspectedEnemy = null;
      _highlightUnlockedSectors = null;
      _highlightSectors = _starNeedsSector(id);
      _cannonConfirm = _starNeedsCannonConfirm(id);
      _equipPick = _starNeedsEquip(id);
      // Suppressive Fire: push — cannot target outer row (ref starcard_example1).
      if (id == 'suppressive_fire') {
        _highlightRings = [1, 2, 3];
      } else if (_starNeedsEnemy(id)) {
        _highlightRings = [1, 2, 3, 4];
      } else if (_starAoeRings(id) != null) {
        _highlightRings = _starAoeRings(id);
      } else {
        _highlightRings = null;
      }
    });
  }

  bool _starNeedsEnemy(String id) =>
      id == 'suppressive_fire' || id == 'defection';

  bool _starNeedsSector(String id) => id == 'bombardment';

  bool _starNeedsEquip(String id) =>
      id == 'war_veteran' ||
      id == 'elite_training' ||
      id == 'new_orders' ||
      id == 'squad_leader';

  bool _starNeedsCannonConfirm(String id) =>
      id == 'a_new_hope' ||
      id == 'reinforcements' ||
      id == 'trap' ||
      id == 'inner_perimeter' ||
      id == 'ion_blast' ||
      id == 'base_shield' ||
      id == 'scout_binoculars';

  /// Yellow range wash + illegal grey for AoE damage stars.
  List<int>? _starAoeRings(String id) {
    switch (id) {
      case 'inner_perimeter':
        return const [1];
      case 'ion_blast':
        return const [1, 2];
      default:
        return null;
    }
  }

  int _starAoeDamage(String id) {
    switch (id) {
      case 'inner_perimeter':
      case 'bombardment':
        return 2;
      case 'ion_blast':
        return 1;
      default:
        return 0;
    }
  }

  void _openSelectionInfo() {
    if (_mode == _SelectMode.inspect && _inspectedEnemy != null) {
      final e = _inspectedEnemy!;
      final name =
          _catalog?.enemyUnits[e.unitId]?.name ?? e.unitId;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF121212),
          title: Text(
            name.toUpperCase(),
            style: const TextStyle(
              color: AppTheme.accent,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              fontSize: 14,
            ),
          ),
          content: Text(
            'Atk ${e.attacks} · FP ${e.firepower} · '
            'Eva ${e.evasion} · HP ${e.health}/${e.maxHealth}'
            '${e.perks.isEmpty ? '' : '\nPerks: ${e.perks.join(', ')}'}',
            style: const TextStyle(fontSize: 13, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('CLOSE'),
            ),
          ],
        ),
      );
      return;
    }
    if (_selectedHandIndex == null) return;
    if (_mode == _SelectMode.star) {
      final i = _selectedHandIndex!;
      if (i < 0 || i >= _s.starHand.length) return;
      final id = _s.starHand[i].cardId;
      final def = ContentCatalog.instance.starCards[id];
      if (def == null) return;
      showStarCardDetailDialog(
        context: context,
        def: def,
        artPath: ContentCatalog.instance.artFor(id),
        quantity: 1,
        deckTotal: 1,
        readOnly: true,
      );
      return;
    }
    if (_mode == _SelectMode.unit) {
      final i = _selectedHandIndex!;
      if (i < 0 || i >= _s.unitHand.length) return;
      final card = _s.unitHand[i];
      final def = _catalog!.requirePlayerUnit(card.cardId);
      final stats = def.statsAt(card.rank);
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF121212),
          title: Text(
            def.name.toUpperCase(),
            style: const TextStyle(
              color: AppTheme.accent,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              fontSize: 14,
            ),
          ),
          content: Text(
            'Rank ${card.rank}\n'
            'Atk ${stats.attacks} · FP ${stats.firepower} · '
            'Eva ${stats.evasion} · HP ${stats.health}',
            style: const TextStyle(fontSize: 13, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('CLOSE'),
            ),
          ],
        ),
      );
    }
  }

  void _onCannonTap() {
    if (_busy) return;
    // Instant star confirm via highlighted cannon.
    if (_mode == _SelectMode.star &&
        _cannonConfirm &&
        _selectedHandIndex != null) {
      _runAction(PlayStarCard(starHandIndex: _selectedHandIndex!));
      return;
    }
    // Must clear unit/star/inspect first — cannon never steals that selection.
    if (_mode == _SelectMode.unit ||
        _mode == _SelectMode.star ||
        _mode == _SelectMode.inspect) {
      return;
    }
    if (_s.cannonFiredThisTurn) return;
    if (_mode == _SelectMode.cannon) {
      _clearSelect();
      return;
    }
    setState(() {
      _mode = _SelectMode.cannon;
      _selectedHandIndex = null;
      _inspectedEnemy = null;
      _highlightRings = [1, 2, 3, 4];
      _highlightUnlockedSectors = null;
      _highlightSectors = false;
      _cannonConfirm = false;
      _equipPick = false;
    });
  }

  void _onEnemyTap(BoardEnemy enemy) {
    if (_busy) return;
    if (_mode == _SelectMode.unit && _selectedHandIndex != null) {
      final card = _s.unitHand[_selectedHandIndex!];
      final def = _catalog!.requirePlayerUnit(card.cardId);
      if (!def.canTarget(
        enemyRange: enemy.range,
        enemySector: enemy.sector,
        unlockedSectors: card.unlockedSectors,
        attackAnywhere: card.attackAnywhere,
      )) {
        // Illegal targets are already dimmed — no toast.
        return;
      }
      _prepareDuel(unitCard: card, enemy: enemy);
      _runAction(
        EngageEnemy(
          unitHandIndex: _selectedHandIndex!,
          enemyInstanceId: enemy.instanceId,
        ),
      );
      return;
    }
    if (_mode == _SelectMode.cannon) {
      _runAction(FireCannon(enemyInstanceId: enemy.instanceId));
      return;
    }
    if (_mode == _SelectMode.star && _selectedHandIndex != null) {
      final id = _s.starHand[_selectedHandIndex!].cardId;
      if (_starNeedsEnemy(id)) {
        if (id == 'defection') {
          final partners = _s.enemies
              .where(
                (e) =>
                    e.instanceId != enemy.instanceId &&
                    e.sector == enemy.sector &&
                    e.range == enemy.range,
              )
              .toList();
          if (partners.length != 1) return;
          _prepareDefectionDuel(sideA: enemy, sideB: partners.first);
        }
        _runAction(
          PlayStarCard(
            starHandIndex: _selectedHandIndex!,
            targetEnemyId: enemy.instanceId,
          ),
        );
        return;
      }
      // Bombardment: tapping an enemy counts as that sector.
      if (_starNeedsSector(id)) {
        _runAction(
          PlayStarCard(
            starHandIndex: _selectedHandIndex!,
            targetSector: enemy.sector,
          ),
        );
      }
      return;
    }
    // Idle / inspect: show HP chrome + left-rail enemy stats.
    if (_mode == _SelectMode.idle || _mode == _SelectMode.inspect) {
      setState(() {
        if (_mode == _SelectMode.inspect &&
            _inspectedEnemy?.instanceId == enemy.instanceId) {
          _mode = _SelectMode.idle;
          _inspectedEnemy = null;
        } else {
          _mode = _SelectMode.inspect;
          _inspectedEnemy = enemy;
          _selectedHandIndex = null;
          _highlightRings = null;
          _highlightUnlockedSectors = null;
          _highlightSectors = false;
          _cannonConfirm = false;
          _equipPick = false;
        }
      });
    }
  }

  void _onSectorTap(int sector) {
    if (_mode == _SelectMode.star &&
        _selectedHandIndex != null &&
        _starNeedsSector(_s.starHand[_selectedHandIndex!].cardId)) {
      _runAction(
        PlayStarCard(
          starHandIndex: _selectedHandIndex!,
          targetSector: sector,
        ),
      );
    }
  }

  void _discardSelected() {
    if (_selectedHandIndex == null) return;
    if (_mode != _SelectMode.unit && _mode != _SelectMode.star) return;
    final kind =
        _mode == _SelectMode.unit ? HandCardKindRef.unit : HandCardKindRef.star;
    _runAction(DiscardCard(kind: kind, handIndex: _selectedHandIndex!));
  }

  Future<void> _openMenu() async {
    final choice = await showDialog<_MenuChoice>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Menu'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Progress is not saved mid-siege.'),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, _MenuChoice.resume),
              child: const Text('Resume'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.pop(ctx, _MenuChoice.restart),
              child: const Text('Restart'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.pop(ctx, _MenuChoice.abandon),
              child: const Text('Abandon'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null || choice == _MenuChoice.resume) return;
    if (choice == _MenuChoice.restart) {
      final args = widget.args;
      if (args == null) return;
      Navigator.of(context).pushReplacementNamed(
        AppRoutes.battlefield,
        arguments: BattlefieldArgs(
          siegeId: args.siegeId,
          deckEntries: Map<String, int>.from(args.deckEntries),
        ),
      );
      return;
    }
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.hub,
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!),
              FilledButton(
                onPressed: () => Navigator.of(context).pushNamedAndRemoveUntil(
                  AppRoutes.hub,
                  (r) => false,
                ),
                child: const Text('Back'),
              ),
            ],
          ),
        ),
      );
    }
    if (_engine == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final s = _s;
    final siegeDef = _catalog!.requireSiege(s.siegeId);
    final thresholds = siegeDef.starScoreThresholds;
    // Board + not-yet-spawned script events (current turn already spawned).
    final enemiesLeft = s.enemies.length +
        siegeDef.spawnScript.where((e) => e.turn > s.turn).length;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(AssetPaths.endor, fit: BoxFit.cover),
          const ColoredBox(color: Color(0x66070B14)),
          SafeArea(
            child: Column(
              children: [
                _TopHud(
                  score: s.score,
                  multiplier: s.multiplier,
                  starsEarned: s.starsEarned,
                  thresholds: thresholds,
                  baseHp: s.baseHp,
                  cannonEnergy: s.cannonHudEnergy,
                  enemiesLeft: enemiesLeft,
                  discardPoints: s.discardPoints,
                  discardMax: _catalog?.tunables.discardPointsMax ?? 2,
                  onMenu: _openMenu,
                ),
                Expanded(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Star hand — full height; discard overlays in gutter.
                          SizedBox(
                            width: 88,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: _HandColumn(
                                isStarHand: true,
                                cards: s.starHand,
                                selectedIndex: _mode == _SelectMode.star
                                    ? _selectedHandIndex
                                    : null,
                                dimUnselected:
                                    _mode != _SelectMode.idle &&
                                        _mode != _SelectMode.cannon &&
                                        _mode != _SelectMode.inspect,
                                artFor: (id) =>
                                    ContentCatalog.instance.artFor(id),
                                onTap: _onStarTap,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                // Stage top-aligned; frees bottom band.
                                Expanded(
                                  child: Stack(
                                    fit: StackFit.expand,
                                    clipBehavior: Clip.none,
                                    children: [
                                      _BoardArea(
                                        state: s,
                                        highlightRings: _highlightRings,
                                        highlightSectors:
                                            _highlightSectors
                                                ? {0, 1, 2, 3}
                                                : _highlightUnlockedSectors,
                                        greyOutIllegal: _mode ==
                                                _SelectMode.unit ||
                                            _mode ==
                                                _SelectMode.cannon ||
                                            (_mode ==
                                                    _SelectMode.star &&
                                                _highlightRings !=
                                                    null),
                                        onlyDoubleStackTargets: _mode ==
                                                _SelectMode.star &&
                                            _selectedHandIndex != null &&
                                            _selectedHandIndex! <
                                                s.starHand.length &&
                                            s
                                                    .starHand[
                                                        _selectedHandIndex!]
                                                    .cardId ==
                                                'defection',
                                        showEnemyChrome: !_duelVisible &&
                                            (_mode ==
                                                    _SelectMode.unit ||
                                                _mode ==
                                                    _SelectMode.star ||
                                                _mode ==
                                                    _SelectMode
                                                        .cannon),
                                        inspectedEnemyId:
                                            _mode == _SelectMode.inspect
                                                ? _inspectedEnemy
                                                    ?.instanceId
                                                : null,
                                        expectedDamageFor:
                                            !_duelVisible &&
                                                    _mode ==
                                                        _SelectMode.unit
                                                ? _expectedDamageVs
                                                : !_duelVisible &&
                                                        _mode ==
                                                            _SelectMode
                                                                .cannon
                                                    ? _expectedCannonDamageVs
                                                    : !_duelVisible &&
                                                            _mode ==
                                                                _SelectMode
                                                                    .star &&
                                                            _selectedHandIndex !=
                                                                null &&
                                                            _selectedHandIndex! <
                                                                s
                                                                    .starHand
                                                                    .length &&
                                                            _starAoeDamage(
                                                                  s
                                                                      .starHand[
                                                                          _selectedHandIndex!]
                                                                      .cardId,
                                                                ) >
                                                                0
                                                        ? _expectedStarDamageVs
                                                        : null,
                                        pulse: _pulseController,
                                        starHits: _starHits,
                                        onEnemyTap: _onEnemyTap,
                                        onCannonTap: _onCannonTap,
                                        onSectorTap: _onSectorTap,
                                        cannonSelected: _mode ==
                                                _SelectMode.cannon ||
                                            _cannonConfirm,
                                        // Pass taps through to near-base
                                        // enemies while a hand card is
                                        // selected (except star→cannon).
                                        cannonInteractive: _mode ==
                                                _SelectMode.idle ||
                                            _mode ==
                                                _SelectMode.cannon ||
                                            _cannonConfirm,
                                        duel: _duelVisible &&
                                                _duelPlayer != null &&
                                                _duelEnemy != null &&
                                                _duelSector != null &&
                                                _duelRange != null
                                            ? _BoardDuel(
                                                player: _duelPlayer!,
                                                enemy: _duelEnemy!,
                                                swing: _duelSwing,
                                                sector: _duelSector!,
                                                range: _duelRange!,
                                                hideEnemyInstanceIds:
                                                    _duelHideEnemyIds,
                                              )
                                            : null,
                                      ),
                                      if (_rankUpToast != null)
                                        Positioned.fill(
                                          child: IgnorePointer(
                                            child: Center(
                                              child: _RankUpToast(
                                                info: _rankUpToast!,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                // Shared centered slot: descriptor or
                                // END TURN (same anchor).
                                SizedBox(
                                  height: _SelectionInfoStrip.height,
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      4,
                                      0,
                                      4,
                                      4,
                                    ),
                                    child: Center(
                                      child: _mode ==
                                                  _SelectMode.idle &&
                                              !_duelVisible
                                          ? FilledButton(
                                              onPressed: _busy
                                                  ? null
                                                  : _endTurn,
                                              child: const Text(
                                                'END TURN',
                                              ),
                                            )
                                          : ConstrainedBox(
                                              constraints:
                                                  const BoxConstraints(
                                                maxWidth: 88 * 2.25,
                                              ),
                                              child:
                                                  _SelectionInfoStrip(
                                                mode: _mode,
                                                selectedHandIndex:
                                                    _selectedHandIndex,
                                                inspectedEnemy:
                                                    _inspectedEnemy,
                                                state: s,
                                                catalog: _catalog!,
                                                onInfo:
                                                    _openSelectionInfo,
                                              ),
                                            ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Unit hand — full height; discard overlays in gutter.
                          SizedBox(
                            width: 88,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: _HandColumn(
                                isStarHand: false,
                                cards: s.unitHand,
                                selectedIndex: _mode == _SelectMode.unit
                                    ? _selectedHandIndex
                                    : null,
                                dimUnselected:
                                    _mode != _SelectMode.idle &&
                                        _mode != _SelectMode.cannon &&
                                        _mode != _SelectMode.inspect &&
                                        !_equipPick,
                                highlightAll: _equipPick,
                                artFor: (id) =>
                                    ArtLookup.instance.unitCardFor(id),
                                onTap: _onUnitTap,
                              ),
                            ),
                          ),
                        ],
                      ),
                      // Star discard — gutter to the right of star hand.
                      Positioned(
                        left: 88,
                        bottom: 6,
                        width: 88,
                        child: _DiscardSlot(
                          visible: !_busy &&
                              !_duelVisible &&
                              s.discardPoints > 0 &&
                              _mode == _SelectMode.star &&
                              _selectedHandIndex != null,
                          onDiscard: _discardSelected,
                        ),
                      ),
                      // Unit discard — gutter to the left of unit hand.
                      Positioned(
                        right: 88,
                        bottom: 6,
                        width: 88,
                        child: _DiscardSlot(
                          visible: !_busy &&
                              !_duelVisible &&
                              s.discardPoints > 0 &&
                              _mode == _SelectMode.unit &&
                              _selectedHandIndex != null,
                          onDiscard: _discardSelected,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BoardDuel {
  _BoardDuel({
    required this.player,
    required this.enemy,
    required this.swing,
    required this.sector,
    required this.range,
    this.hideEnemyInstanceIds = const {},
  });

  final _DuelFighter player;
  final _DuelFighter enemy;
  final EngagementSwing? swing;
  final int sector;
  final int range;
  /// Board tokens to hide while duel fighters are shown (1 for engage, 2 for Defection).
  final Set<String> hideEnemyInstanceIds;
}

class _DuelFighter {
  _DuelFighter({
    required this.unitId,
    required this.name,
    required this.modelPath,
    required this.attacks,
    required this.firepower,
    required this.evasion,
    required this.health,
    required this.maxHealth,
    required this.perks,
  });

  final String unitId;
  final String name;
  final String? modelPath;
  final int attacks;
  final int firepower;
  final int evasion;
  int health;
  final int maxHealth;
  final List<String> perks;
}

class _TopHud extends StatelessWidget {
  const _TopHud({
    required this.score,
    required this.multiplier,
    required this.starsEarned,
    required this.thresholds,
    required this.baseHp,
    required this.cannonEnergy,
    required this.enemiesLeft,
    required this.discardPoints,
    required this.discardMax,
    required this.onMenu,
  });

  final int score;
  final double multiplier;
  final int starsEarned;
  final Map<int, int> thresholds;
  final int baseHp;
  final int cannonEnergy;
  final int enemiesLeft;
  final int discardPoints;
  final int discardMax;
  final VoidCallback onMenu;

  static String _multLabel(double m) {
    final capped = m.clamp(1.0, 3.0);
    if ((capped - capped.roundToDouble()).abs() < 0.001) {
      return '${capped.round()}x';
    }
    return '${capped.toStringAsFixed(2)}x';
  }

  @override
  Widget build(BuildContext context) {
    final t1 = thresholds[1] ?? 100;
    final t2 = thresholds[2] ?? 250;
    final t3 = thresholds[3] ?? 500;
    double progress;
    if (score >= t3) {
      progress = 1;
    } else if (score >= t2) {
      progress = 0.66 + 0.34 * ((score - t2) / (t3 - t2));
    } else if (score >= t1) {
      progress = 0.33 + 0.33 * ((score - t1) / (t2 - t1));
    } else {
      progress = 0.33 * (score / t1);
    }

    const hudH = 36.0;
    // Mirrored pair widths: MENU↔discard, score↔enemies, HP↔cannon.
    const menuDiscardW = 64.0;
    const scoreEnemiesW = 148.0;
    const meterW = 112.0;
    const hudLabel = TextStyle(
      color: Colors.white,
      fontWeight: FontWeight.w700,
      fontSize: 12,
      height: 1.0,
      letterSpacing: 0.2,
    );
    const hudValue = TextStyle(
      color: Colors.white,
      fontWeight: FontWeight.w800,
      fontSize: 13,
      height: 1.0,
    );

    Widget pill({
      required Widget child,
      Color? color,
      double? width,
    }) =>
        SizedBox(
          height: hudH,
          width: width,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color ?? const Color(0xB3000000),
              borderRadius: BorderRadius.circular(hudH / 2),
            ),
            child: child,
          ),
        );

    final menuPill = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onMenu,
        borderRadius: BorderRadius.circular(hudH / 2),
        child: pill(
          width: menuDiscardW,
          child: const Text('MENU', style: hudLabel),
        ),
      ),
    );

    final scorePill = pill(
      width: scoreEnemiesW,
      child: Row(
        children: [
          Text(_multLabel(multiplier), style: hudValue),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    for (var i = 1; i <= 3; i++)
                      Icon(
                        i <= starsEarned ? Icons.star : Icons.star_border,
                        size: 13,
                        color: i <= starsEarned
                            ? Colors.amber
                            : Colors.white54,
                      ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '$score',
                        style: hudLabel,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: progress.clamp(0.0, 1.0),
                    minHeight: 3,
                    backgroundColor: Colors.white24,
                    color: Colors.amber,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    Widget meterPill({
      required String iconAsset,
      required double fill,
      required String value,
      Color? color,
      Color barColor = Colors.white,
      Color trackColor = Colors.white24,
    }) =>
        pill(
          width: meterW,
          color: color,
          child: Row(
            children: [
              Image.asset(
                iconAsset,
                width: 18,
                height: 18,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
                isAntiAlias: true,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: fill.clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: trackColor,
                    color: barColor,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 16,
                child: Text(
                  value,
                  style: hudValue,
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
        );

    final hpPill = meterPill(
      iconAsset: AssetPaths.hudRebelIcon,
      fill: baseHp / 10,
      value: '$baseHp',
      color: const Color(0xD0C62828),
      barColor: Colors.white,
      trackColor: Colors.black38,
    );

    final cannonPill = meterPill(
      iconAsset: AssetPaths.hudCannonIcon,
      fill: cannonEnergy / 5,
      value: '$cannonEnergy',
    );

    final enemiesPill = pill(
      width: scoreEnemiesW,
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'ENEMIES LEFT',
              style: hudLabel,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Text('$enemiesLeft', style: hudValue),
        ],
      ),
    );

    final discardPill = pill(
      width: menuDiscardW,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < discardMax; i++) ...[
            if (i > 0) const SizedBox(width: 5),
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < discardPoints
                    ? const Color(0xFFD4A017)
                    : Colors.transparent,
                border: Border.all(
                  color: const Color(0xFFD4A017),
                  width: 1.5,
                ),
              ),
            ),
          ],
        ],
      ),
    );

    // Symmetric: left cluster | gap | right cluster.
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      child: SizedBox(
        height: hudH,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            menuPill,
            const SizedBox(width: 6),
            scorePill,
            const SizedBox(width: 6),
            hpPill,
            const Spacer(),
            cannonPill,
            const SizedBox(width: 6),
            enemiesPill,
            const SizedBox(width: 6),
            discardPill,
          ],
        ),
      ),
    );
  }
}

class _TrapGlyph extends StatelessWidget {
  const _TrapGlyph({required this.opacity});

  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: const Alignment(0.0, -0.08),
      child: IgnorePointer(
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: opacity,
          child: Container(
            width: 26,
            height: 26,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(blurRadius: 5, color: Color(0x88000000)),
              ],
            ),
            child: Image.asset(
              AssetPaths.trapIcon,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),
      ),
    );
  }
}

class _HandColumn extends StatelessWidget {
  const _HandColumn({
    required this.isStarHand,
    required this.cards,
    required this.artFor,
    required this.onTap,
    this.selectedIndex,
    this.highlightAll = false,
    this.dimUnselected = false,
  });

  static const slotCount = 3;
  /// Matches empty-slot / unit-card PNGs (220×320).
  static const cardAspect = 220 / 320;

  final bool isStarHand;
  final List<HandCard> cards;
  final String? Function(String id) artFor;
  final ValueChanged<int> onTap;
  final int? selectedIndex;
  final bool highlightAll;
  final bool dimUnselected;

  @override
  Widget build(BuildContext context) {
    final emptySlot =
        isStarHand ? AssetPaths.emptyStarSlot : AssetPaths.emptyUnitSlot;
    return Column(
      children: [
        for (var i = 0; i < slotCount; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                var w = constraints.maxWidth;
                var h = w / cardAspect;
                if (h > constraints.maxHeight) {
                  h = constraints.maxHeight;
                  w = h * cardAspect;
                }
                final face = SizedBox(
                  width: w,
                  height: h,
                  child: i < cards.length
                      ? _HandCardFace(
                          artPath: artFor(cards[i].cardId) ?? emptySlot,
                          selected: selectedIndex == i || highlightAll,
                          dimmed: dimUnselected && selectedIndex != i,
                          showZonePie: cards[i].cardId == 'a_wing',
                          unlockedSectors: cards[i].unlockedSectors,
                          // Units only: gold elite badge after first rank-up.
                          // A-Wing keeps the sector pie instead (never this mark).
                          showRankMark: !isStarHand &&
                              cards[i].cardId != 'a_wing' &&
                              cards[i].rank > 0,
                          hasBoost: cards[i].hasBoost,
                          onTap: () => onTap(i),
                        )
                      : Opacity(
                          opacity: 0.45,
                          child: Image.asset(
                            emptySlot,
                            fit: BoxFit.fill,
                          ),
                        ),
                );
                return Center(child: face);
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _HandCardFace extends StatelessWidget {
  const _HandCardFace({
    required this.artPath,
    required this.selected,
    required this.dimmed,
    required this.showZonePie,
    required this.unlockedSectors,
    required this.hasBoost,
    required this.onTap,
    this.showRankMark = false,
  });

  final String artPath;
  final bool selected;
  final bool dimmed;
  final bool showZonePie;
  final Set<int> unlockedSectors;
  /// Gold elite badge after rank-up (non–A-Wing units only).
  final bool showRankMark;
  final bool hasBoost;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 120),
        opacity: dimmed ? 0.38 : 1,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          decoration: BoxDecoration(
            border: Border.all(
              color: selected ? AppTheme.accent : Colors.white24,
              width: selected ? 2 : 1,
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(artPath, fit: BoxFit.fill),
              if (showZonePie)
                Positioned(
                  left: 4,
                  top: 4,
                  child: _ZonePie(unlocked: unlockedSectors),
                ),
              if (showRankMark)
                const Positioned(
                  left: 3,
                  top: 3,
                  child: _GoldRankMark(),
                ),
              if (hasBoost)
                const Positioned(
                  right: 3,
                  top: 3,
                  child: Icon(
                    Icons.star,
                    size: 12,
                    color: Colors.amber,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Card-width DISCARD control under the matching hand (star or unit).
class _DiscardSlot extends StatelessWidget {
  const _DiscardSlot({
    required this.visible,
    required this.onDiscard,
  });

  static const height = 40.0;

  final bool visible;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();
    return SizedBox(
      width: double.infinity,
      height: height,
      child: Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 2),
        child: Material(
          color: const Color(0xCC0B1220),
          child: InkWell(
            onTap: onDiscard,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: AppTheme.accent, width: 1.5),
              ),
              child: const Center(
                child: Text(
                  'DISCARD',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: AppTheme.accent,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fixed-height selection panel under the star hand (phone D1–D2).
class _SelectionInfoStrip extends StatelessWidget {
  const _SelectionInfoStrip({
    required this.mode,
    required this.selectedHandIndex,
    required this.state,
    required this.catalog,
    required this.onInfo,
    this.inspectedEnemy,
  });

  static const height = 72.0;

  final _SelectMode mode;
  final int? selectedHandIndex;
  final BoardEnemy? inspectedEnemy;
  final SiegeState state;
  final EngineCatalog catalog;
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    Widget? body;
    if (mode == _SelectMode.inspect && inspectedEnemy != null) {
      final e = inspectedEnemy!;
      final name = catalog.enemyUnits[e.unitId]?.name ?? e.unitId;
      body = _UnitInfoBody(
        name: name,
        attacks: e.attacks,
        firepower: e.firepower,
        evasion: e.evasion,
        health: e.health,
        onInfo: onInfo,
      );
    } else if (selectedHandIndex != null) {
      if (mode == _SelectMode.unit &&
          selectedHandIndex! >= 0 &&
          selectedHandIndex! < state.unitHand.length) {
        final card = state.unitHand[selectedHandIndex!];
        final def = catalog.requirePlayerUnit(card.cardId);
        final stats = def.statsAt(card.rank);
        body = _UnitInfoBody(
          name: def.name,
          attacks: stats.attacks,
          firepower: stats.firepower,
          evasion: stats.evasion,
          health: stats.health,
          onInfo: onInfo,
        );
      } else if (mode == _SelectMode.star &&
          selectedHandIndex! >= 0 &&
          selectedHandIndex! < state.starHand.length) {
        final id = state.starHand[selectedHandIndex!].cardId;
        final def = ContentCatalog.instance.starCards[id];
        if (def != null) {
          body = _StarInfoBody(
            name: def.name,
            effect: def.effect,
            onInfo: onInfo,
          );
        }
      }
    }

    return SizedBox(
      height: height,
      child: body == null
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(2, 2, 2, 4),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xE6121212),
                  border: Border.all(color: const Color(0x44FFFFFF)),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(5, 4, 3, 4),
                  child: body,
                ),
              ),
            ),
    );
  }
}

class _UnitInfoBody extends StatelessWidget {
  const _UnitInfoBody({
    required this.name,
    required this.attacks,
    required this.firepower,
    required this.evasion,
    required this.health,
    required this.onInfo,
  });

  final String name;
  final int attacks;
  final int firepower;
  final int evasion;
  final int health;
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                name.toUpperCase(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppTheme.accent,
                  fontWeight: FontWeight.w800,
                  fontSize: 9,
                  height: 1.1,
                  letterSpacing: 0.3,
                ),
              ),
            ),
            _InfoButton(onTap: onInfo),
          ],
        ),
        const Spacer(),
        Wrap(
          spacing: 4,
          runSpacing: 2,
          children: [
            _StatChip(Icons.gps_fixed, attacks),
            _StatChip(Icons.my_location, firepower),
            _StatChip(Icons.flash_on, evasion),
            _StatChip(Icons.add, health),
            const _StatChip(Icons.shield, 0),
          ],
        ),
      ],
    );
  }
}

class _StarInfoBody extends StatelessWidget {
  const _StarInfoBody({
    required this.name,
    required this.effect,
    required this.onInfo,
  });

  final String name;
  final String effect;
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    final body = effect.trim().isEmpty ? '—' : effect.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                name.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppTheme.accent,
                  fontWeight: FontWeight.w800,
                  fontSize: 9,
                  letterSpacing: 0.3,
                ),
              ),
            ),
            _InfoButton(onTap: onInfo),
          ],
        ),
        const SizedBox(height: 3),
        Expanded(
          child: Text(
            body,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 9,
              height: 1.2,
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoButton extends StatelessWidget {
  const _InfoButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: const Padding(
        padding: EdgeInsets.all(2),
        child: Icon(
          Icons.info_outline,
          size: 14,
          color: AppTheme.accent,
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip(this.icon, this.value);

  final IconData icon;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 9, color: AppTheme.accent),
        const SizedBox(width: 1),
        Text(
          '$value',
          style: const TextStyle(
            color: AppTheme.accent,
            fontSize: 9,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
      ],
    );
  }
}

/// Gold elite-training badge shown on ranked-up units (rank ≥ 1).
/// A-Wing uses [_ZonePie] instead and never shows this mark.
class _GoldRankMark extends StatelessWidget {
  const _GoldRankMark();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 16,
      height: 16,
      child: CustomPaint(painter: _GoldRankPainter()),
    );
  }
}

/// Gold disc with the split white “house/wing” glyph from Elite Training.
class _GoldRankPainter extends CustomPainter {
  const _GoldRankPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2;

    // Metallic gold disc.
    final disc = Paint()
      ..shader = const RadialGradient(
        colors: [
          Color(0xFFF5E6A3),
          Color(0xFFE8C547),
          Color(0xFFB8922A),
        ],
        stops: [0.15, 0.55, 1],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r, disc);

    // Soft rim.
    canvas.drawCircle(
      c,
      r - 0.4,
      Paint()
        ..color = const Color(0x66FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );

    // Two white halves: peaked roof / wings with a thin gold gap.
    final white = Paint()..color = const Color(0xFFF8F8F8);
    final gap = size.width * 0.045;
    final inset = size.width * 0.22;
    final top = size.height * 0.22;
    final midY = size.height * 0.42;
    final bot = size.height * 0.72;
    final outerX = inset;
    final peakX = size.width / 2;

    final left = Path()
      ..moveTo(peakX - gap, top)
      ..lineTo(outerX, midY)
      ..lineTo(outerX, bot)
      ..lineTo(peakX - gap, bot)
      ..close();
    final right = Path()
      ..moveTo(peakX + gap, top)
      ..lineTo(size.width - outerX, midY)
      ..lineTo(size.width - outerX, bot)
      ..lineTo(peakX + gap, bot)
      ..close();
    canvas.drawPath(left, white);
    canvas.drawPath(right, white);
  }

  @override
  bool shouldRepaint(covariant _GoldRankPainter oldDelegate) => false;
}

class _BoardArea extends StatelessWidget {
  const _BoardArea({
    required this.state,
    required this.highlightRings,
    required this.highlightSectors,
    required this.greyOutIllegal,
    required this.showEnemyChrome,
    required this.pulse,
    required this.onEnemyTap,
    required this.onCannonTap,
    required this.onSectorTap,
    required this.cannonSelected,
    this.cannonInteractive = true,
    this.onlyDoubleStackTargets = false,
    this.expectedDamageFor,
    this.inspectedEnemyId,
    this.starHits = const [],
    this.duel,
  });

  final SiegeState state;
  final List<int>? highlightRings;
  /// Bombardment (all) or A-Wing unlocked sectors.
  final Set<int>? highlightSectors;
  final bool greyOutIllegal;
  /// Defection: only enemies sharing a cell with another are legal.
  final bool onlyDoubleStackTargets;
  final bool showEnemyChrome;
  final Animation<double> pulse;
  final int Function(BoardEnemy enemy)? expectedDamageFor;
  final String? inspectedEnemyId;
  final List<_StarHitFx> starHits;
  final ValueChanged<BoardEnemy> onEnemyTap;
  final VoidCallback onCannonTap;
  final ValueChanged<int> onSectorTap;
  final bool cannonSelected;
  /// When false, hub ignores pointer so near-base enemies remain tappable.
  final bool cannonInteractive;
  final _BoardDuel? duel;

  static const _stageAspect = 1000 / 577;
  static const _crosshair = Alignment(0.0, -0.30);
  static const _enemyToken = BoardLayout.enemyTokenSize;

  /// NW/NE sit behind the hub art; SE/SW sit in front of shield arcs.
  static bool _isFrontSector(int sector) => sector == 2 || sector == 3;

  bool _illegal(BoardEnemy e, Map<String, List<BoardEnemy>> byCell) {
    if (!greyOutIllegal) return false;
    if (onlyDoubleStackTargets) {
      final n = byCell['${e.sector}_${e.range}']?.length ?? 0;
      return n < 2;
    }
    if (highlightSectors != null && highlightRings == null) {
      return !highlightSectors!.contains(e.sector);
    }
    if (highlightRings != null && highlightSectors != null) {
      return !highlightRings!.contains(e.range) ||
          !highlightSectors!.contains(e.sector);
    }
    if (highlightRings != null) {
      return !highlightRings!.contains(e.range);
    }
    if (highlightSectors != null) {
      return !highlightSectors!.contains(e.sector);
    }
    return false;
  }

  List<Widget> _enemyModelWidgets({
    required BoardLayout layout,
    required Map<String, List<BoardEnemy>> byCell,
    required bool frontOnly,
    required bool duelDim,
  }) {
    const token = _enemyToken;
    const half = token / 2;
    // Collect then depth-sort: smaller screen-Y = farther = paint under.
    // Fixes top-half pairs where the back unit was drawing on top.
    final layered = <({BoardEnemy e, Offset pos})>[];
    for (final entry in byCell.entries) {
      for (var i = 0; i < entry.value.length; i++) {
        final e = entry.value[i];
        if (_isFrontSector(e.sector) != frontOnly) continue;
        layered.add((
          e: e,
          pos: layout.position(
            sector: e.sector,
            range: e.range,
            stackIndex: i,
            stackCount: entry.value.length,
          ),
        ));
      }
    }
    // Perspective depth: back half paints outer→inner; front half inner→outer.
    // (dy-only sort was still letting far units cover nearer ones on top spokes.)
    layered.sort((a, b) {
      final byRange = frontOnly
          ? a.e.range.compareTo(b.e.range)
          : b.e.range.compareTo(a.e.range);
      if (byRange != 0) return byRange;
      return a.pos.dy.compareTo(b.pos.dy);
    });

    final out = <Widget>[];
    for (final item in layered) {
      final e = item.e;
      final pos = item.pos;
      final illegal = _illegal(e, byCell);
      final hitFx =
          starHits.where((h) => h.instanceId == e.instanceId).toList();
      final model = ArtLookup.instance.modelFor(e.unitId);
      final faceLeft = pos.dx >= layout.hub.dx;
      final opacity = (illegal || duelDim) ? 0.35 : 1.0;
      out.add(
        Positioned(
          left: pos.dx - half,
          // Bias down so model feet sit on the UV point.
          top: pos.dy - (token * 0.62),
          width: token,
          height: token,
          child: GestureDetector(
            onTap: () => onEnemyTap(e),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 150),
              opacity: opacity,
              child: _EnemyTokenFx(
                shaking: hitFx.isNotEmpty,
                floater: hitFx.isEmpty ? null : '-${hitFx.first.damage}',
                banner: hitFx.isEmpty ? null : hitFx.first.banner,
                child: SizedBox(
                  width: token,
                  height: token,
                  child: model == null
                      ? Icon(Icons.person, size: token * 0.7)
                      : Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.diagonal3Values(
                            faceLeft ? -1.0 : 1.0,
                            1.0,
                            1.0,
                          ),
                          child: Image.asset(model, fit: BoxFit.contain),
                        ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
      child: Align(
        alignment: Alignment.topCenter,
        child: AspectRatio(
          aspectRatio: _stageAspect,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final layout = BoardLayout(
                Size(constraints.maxWidth, constraints.maxHeight),
              );
              final byCell = <String, List<BoardEnemy>>{};
              for (final e in state.enemies) {
                if (duel?.hideEnemyInstanceIds.contains(e.instanceId) == true) {
                  continue;
                }
                final key = '${e.sector}_${e.range}';
                byCell.putIfAbsent(key, () => []).add(e);
              }
              final duelPos = duel == null
                  ? null
                  : layout.position(sector: duel!.sector, range: duel!.range);

              return Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.none,
                children: [
                  Image.asset(AssetPaths.stage, fit: BoxFit.fill),
                  if (highlightRings != null)
                    for (final ring in highlightRings!)
                      if (ring >= 1 && ring <= 4)
                        Image.asset(
                          AssetPaths.overlayRanges[ring - 1],
                          fit: BoxFit.fill,
                          excludeFromSemantics: true,
                        ),
                  if (highlightSectors != null)
                    for (final sector in highlightSectors!)
                      if (sector >= 0 && sector <= 3)
                        Image.asset(
                          AssetPaths.overlaySectors[sector],
                          fit: BoxFit.fill,
                          excludeFromSemantics: true,
                        ),
                  if (highlightSectors != null &&
                      highlightSectors!.length == 4)
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (d) {
                          final sector = layout.sectorAt(d.localPosition);
                          if (sector != null) onSectorTap(sector);
                        },
                      ),
                    ),
                  // Z-order by depth: back (NW/NE) under hub, front (SE/SW) over.
                  ..._enemyModelWidgets(
                    layout: layout,
                    byCell: byCell,
                    frontOnly: false,
                    duelDim: duel != null,
                  ),
                  // Dead / removed star targets still need floaters at last cell.
                  for (final hit in starHits)
                    if (!state.enemies
                        .any((e) => e.instanceId == hit.instanceId))
                      Builder(
                        builder: (context) {
                          final pos = layout.position(
                            sector: hit.sector,
                            range: hit.range,
                          );
                          return Positioned(
                            left: pos.dx - 40,
                            top: pos.dy - 72,
                            width: 80,
                            height: 56,
                            child: IgnorePointer(
                              child: _EnemyTokenFx(
                                shaking: true,
                                floater: '-${hit.damage}',
                                banner: hit.banner,
                                child: const SizedBox.shrink(),
                              ),
                            ),
                          );
                        },
                      ),
                  // Hub between back and front tokens. Slightly dimmed in duel.
                  Align(
                    alignment: _crosshair,
                    child: FractionallySizedBox(
                      widthFactor: 0.23,
                      child: AspectRatio(
                        aspectRatio: 334 / 232,
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 150),
                          opacity: duel != null ? 0.55 : 1,
                          // Hub z: cannon over back units, shields over cannon
                          // (covers feet sticking under the blue arcs).
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              IgnorePointer(
                                ignoring: !cannonInteractive,
                                child: GestureDetector(
                                  onTap: onCannonTap,
                                  child: AnimatedContainer(
                                    duration:
                                        const Duration(milliseconds: 120),
                                    decoration: cannonSelected
                                        ? BoxDecoration(
                                            shape: BoxShape.circle,
                                            boxShadow: [
                                              BoxShadow(
                                                color: AppTheme.accent
                                                    .withValues(alpha: 0.65),
                                                blurRadius: 18,
                                                spreadRadius: 4,
                                              ),
                                            ],
                                          )
                                        : null,
                                    child: Image.asset(
                                      AssetPaths.cannon,
                                      fit: BoxFit.contain,
                                      filterQuality: FilterQuality.high,
                                    ),
                                  ),
                                ),
                              ),
                              IgnorePointer(
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    for (var i = 0;
                                        i < state.shieldsIntact.length;
                                        i++)
                                      if (state.overchargedShields.length >
                                              i &&
                                          state.overchargedShields[i])
                                        Image.asset(
                                          AssetPaths.shieldOvercharged[i],
                                          fit: BoxFit.contain,
                                          filterQuality: FilterQuality.high,
                                        )
                                      else if (state.shieldsIntact[i])
                                        Image.asset(
                                          AssetPaths.shieldIntact[i],
                                          fit: BoxFit.contain,
                                          filterQuality: FilterQuality.high,
                                        ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // During duel: trap dims with hub and stays under fighters.
                  if (state.trapArmed && duel != null)
                    _TrapGlyph(opacity: 0.55),
                  // Front-quadrant enemies over shields/cannon.
                  ..._enemyModelWidgets(
                    layout: layout,
                    byCell: byCell,
                    frontOnly: true,
                    duelDim: duel != null,
                  ),
                  // Board HP chrome above hub (when not in duel focus).
                  if (duel == null)
                    for (final entry in byCell.entries) ...[
                      for (var i = 0; i < entry.value.length; i++)
                        Builder(
                          builder: (context) {
                            final e = entry.value[i];
                            final illegal = _illegal(e, byCell);
                            final inspecting =
                                inspectedEnemyId == e.instanceId;
                            final showChrome = !illegal &&
                                (showEnemyChrome || inspecting);
                            if (!showChrome) {
                              return const SizedBox.shrink();
                            }
                            final expected = expectedDamageFor != null
                                ? expectedDamageFor!(e)
                                : 0;
                            final pos = layout.position(
                              sector: e.sector,
                              range: e.range,
                              stackIndex: i,
                              stackCount: entry.value.length,
                            );
                            final perkPaths = e.perks
                                .map(ArtLookup.instance.perkIconFor)
                                .whereType<String>()
                                .toList();
                            return Positioned(
                              left: pos.dx - 70,
                              top: pos.dy + (_enemyToken * 0.35),
                              width: 140,
                              child: IgnorePointer(
                                child: Center(
                                  child: _EnemyHpChrome(
                                    firepower: e.firepower,
                                    current: e.health,
                                    max: e.maxHealth,
                                    expectedLoss: expected,
                                    pulse: pulse,
                                    perkIconPaths: perkPaths,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  // Combat pair above board (and above dimmed trap).
                  if (duel != null && duelPos != null) ...[
                    Positioned(
                      left: duelPos.dx - 108,
                      top: duelPos.dy - 56,
                      width: 80,
                      height: 110,
                      child: _DuelToken(
                        fighter: duel!.player,
                        swing: duel!.swing,
                        isPlayer: true,
                        faceLeft: false,
                      ),
                    ),
                    Positioned(
                      left: duelPos.dx + 28,
                      top: duelPos.dy - 56,
                      width: 80,
                      height: 110,
                      child: _DuelToken(
                        fighter: duel!.enemy,
                        swing: duel!.swing,
                        isPlayer: false,
                        faceLeft: true,
                      ),
                    ),
                  ],
                  // Idle: trap highest over the hub.
                  if (state.trapArmed && duel == null)
                    const _TrapGlyph(opacity: 1),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _EnemyHpChrome extends StatelessWidget {
  const _EnemyHpChrome({
    required this.firepower,
    required this.current,
    required this.max,
    required this.expectedLoss,
    required this.pulse,
    this.perkIconPaths = const [],
  });

  final int firepower;
  final int current;
  final int max;
  final int expectedLoss;
  final Animation<double> pulse;
  final List<String> perkIconPaths;

  @override
  Widget build(BuildContext context) {
    final pegs = max.clamp(1, 12);
    final filled = current.clamp(0, pegs);
    final loss = expectedLoss.clamp(0, filled);
    final hasPerks = perkIconPaths.isNotEmpty;

    Widget hpRow() => AnimatedBuilder(
          animation: pulse,
          builder: (context, _) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < pegs; i++)
                  Padding(
                    padding: const EdgeInsets.only(left: 1.5),
                    child: _HpPeg(
                      filled: i < filled,
                      pulsing: loss > 0 && i >= filled - loss && i < filled,
                      pulseT: pulse.value,
                    ),
                  ),
              ],
            );
          },
        );

    final fpBlock = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.filter_center_focus,
          size: 11,
          color: Colors.black87,
        ),
        const SizedBox(width: 2),
        Text(
          '$firepower',
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: Colors.black87,
            height: 1,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );

    return Material(
      color: Colors.transparent,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: 4,
          vertical: hasPerks ? 3 : 2,
        ),
        decoration: BoxDecoration(
          color: const Color(0xE6FFFFFF),
          borderRadius: BorderRadius.circular(3),
          boxShadow: const [
            BoxShadow(blurRadius: 3, color: Color(0x66000000)),
          ],
        ),
        child: hasPerks
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      fpBlock,
                      const SizedBox(width: 14),
                      for (final path in perkIconPaths)
                        Padding(
                          padding: const EdgeInsets.only(left: 2),
                          child: Image.asset(
                            path,
                            width: 12,
                            height: 12,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.high,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  hpRow(),
                ],
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  fpBlock,
                  const SizedBox(width: 4),
                  hpRow(),
                ],
              ),
      ),
    );
  }
}

class _HpPeg extends StatelessWidget {
  const _HpPeg({
    required this.filled,
    required this.pulsing,
    required this.pulseT,
  });

  final bool filled;
  final bool pulsing;
  final double pulseT;

  @override
  Widget build(BuildContext context) {
    Color color;
    if (!filled) {
      color = const Color(0xFF4A4A4A);
    } else if (pulsing) {
      color = Color.lerp(
            const Color(0xFFE53935),
            const Color(0xFFFFF176),
            pulseT,
          ) ??
          const Color(0xFFE53935);
    } else {
      color = const Color(0xFFE53935);
    }
    return Container(
      width: 6,
      height: 9,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(1),
        border: Border.all(color: Colors.black26, width: 0.5),
      ),
    );
  }
}

/// Shake + red -HP floater for star/cannon/trap damage (mirrors duel feedback).
/// Floater overlays above the child via Stack so layout height is unchanged
/// (avoids "bottom overflowed by 10.0 pixels" under every token).
class _EnemyTokenFx extends StatelessWidget {
  const _EnemyTokenFx({
    required this.child,
    required this.shaking,
    this.floater,
    this.banner,
  });

  final Widget child;
  final bool shaking;
  final String? floater;
  final String? banner;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey('hit-fx-$banner-$floater-$shaking'),
      tween: Tween(begin: 0, end: shaking ? 1 : 0),
      duration: const Duration(milliseconds: 220),
      builder: (context, t, child) {
        final dx = shaking ? (t < 0.5 ? -7.0 : 7.0) * (1 - t) : 0.0;
        return Transform.translate(
          offset: Offset(dx, 0),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              child!,
              if (banner != null)
                Positioned(
                  top: -34,
                  left: -24,
                  right: -24,
                  child: Text(
                    banner!,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.0,
                      color: Colors.amber,
                      shadows: [
                        Shadow(blurRadius: 6, color: Colors.black),
                        Shadow(blurRadius: 1, color: Colors.black87),
                      ],
                    ),
                  ),
                ),
              if (floater != null)
                Positioned(
                  top: banner != null ? -16 : -16,
                  left: 0,
                  right: 0,
                  child: Text(
                    floater!,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.6,
                      color: Colors.redAccent,
                      shadows: [
                        Shadow(blurRadius: 6, color: Colors.black),
                        Shadow(blurRadius: 1, color: Colors.black87),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
      child: child,
    );
  }
}

class _DuelToken extends StatelessWidget {
  const _DuelToken({
    required this.fighter,
    required this.swing,
    required this.isPlayer,
    required this.faceLeft,
  });

  final _DuelFighter fighter;
  final EngagementSwing? swing;
  final bool isPlayer;
  final bool faceLeft;

  @override
  Widget build(BuildContext context) {
    final hit = swing != null &&
        ((isPlayer && !swing!.attackerIsPlayer) ||
            (!isPlayer && swing!.attackerIsPlayer));
    final damageHit = hit && swing?.kind == HitResultKind.damage;
    String? floater;
    if (hit && swing != null) {
      switch (swing!.kind) {
        case HitResultKind.damage:
          floater =
              swing!.wasCrit ? 'CRIT -${swing!.damage}' : 'HIT -${swing!.damage}';
        case HitResultKind.blockedByShield:
          floater = 'SHIELD';
        case HitResultKind.blockedByProtect:
          floater = 'PROTECTED!';
        case HitResultKind.zeroDamage:
          floater = 'MISS';
      }
    }
    final model = fighter.modelPath == null
        ? const Icon(Icons.person, size: 40)
        : Transform(
            alignment: Alignment.center,
            transform: Matrix4.diagonal3Values(
              faceLeft ? -1.0 : 1.0,
              1.0,
              1.0,
            ),
            child: Image.asset(fighter.modelPath!, fit: BoxFit.contain),
          );
    return TweenAnimationBuilder<double>(
      key: ValueKey('shake-${swing?.hashCode}-$isPlayer'),
      tween: Tween(begin: 0, end: damageHit ? 1 : 0),
      duration: const Duration(milliseconds: 220),
      builder: (context, t, child) {
        final dx = damageHit ? (t < 0.5 ? -7.0 : 7.0) * (1 - t) : 0.0;
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 20,
                child: floater == null
                    ? const SizedBox.shrink()
                    : Text(
                        floater,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.visible,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.6,
                          color: swing?.wasCrit == true
                              ? Colors.amber
                              : (swing?.kind ==
                                      HitResultKind.blockedByProtect
                                  ? AppTheme.accent
                                  : Colors.redAccent),
                          shadows: const [
                            Shadow(blurRadius: 6, color: Colors.black),
                            Shadow(blurRadius: 1, color: Colors.black87),
                          ],
                        ),
                      ),
              ),
              SizedBox(
                height: 56,
                width: 72,
                child: ClipRect(
                  child: Opacity(
                    opacity: fighter.health <= 0 ? 0.4 : 1,
                    child: model,
                  ),
                ),
              ),
              const SizedBox(height: 22),
            ],
          ),
          // Chrome after model in Stack ⇒ always above the sprite.
          Positioned(
            top: 78,
            left: -28,
            right: -28,
            child: Center(
              child: _EnemyHpChrome(
                firepower: fighter.firepower,
                current: fighter.health.clamp(0, fighter.maxHealth),
                max: fighter.maxHealth,
                expectedLoss: 0,
                pulse: const AlwaysStoppedAnimation(0),
                perkIconPaths: [
                  for (final id in fighter.perks)
                    if (ArtLookup.instance.perkIconFor(id) != null)
                      ArtLookup.instance.perkIconFor(id)!,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RankUpToast extends StatelessWidget {
  const _RankUpToast({required this.info});

  final RankUpInfo info;

  @override
  Widget build(BuildContext context) {
    final parts = <String>[];
    if (info.healthDelta > 0) {
      parts.add('+${info.healthDelta} Health');
    }
    if (info.sectorsGained > 0) {
      parts.add(
        info.sectorsGained == 1
            ? '+1 Quadrant'
            : '+${info.sectorsGained} Quadrants',
      );
    }
    final gain = parts.isEmpty ? 'Rank up' : parts.join(' · ');
    return Material(
      color: Colors.transparent,
      child: Container(
        width: 200,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: const Color(0xE6121212),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0x66FFFFFF)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.military_tech, color: AppTheme.accent, size: 28),
            const SizedBox(height: 8),
            Text(
              info.unitName.toUpperCase(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'RANK ${info.newRank}',
              style: const TextStyle(
                color: AppTheme.accent,
                fontWeight: FontWeight.w900,
                fontSize: 16,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              gain,
              style: const TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small black pizza silhouette for A-Wing unlocked sectors (0=NW…3=SW).
class _ZonePie extends StatelessWidget {
  const _ZonePie({required this.unlocked});

  final Set<int> unlocked;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(18, 18),
      painter: _ZonePiePainter(unlocked: unlocked),
    );
  }
}

class _ZonePiePainter extends CustomPainter {
  _ZonePiePainter({required this.unlocked});

  final Set<int> unlocked;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    // Inset so stroke stays inside CustomPaint bounds (no clip).
    const stroke = 1.2;
    final r = size.width / 2 - stroke;
    final outline = Paint()
      ..color = const Color(0xFF111111)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final fill = Paint()
      ..color = const Color(0xFF111111)
      ..style = PaintingStyle.fill;
    final empty = Paint()
      ..color = const Color(0x66000000)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    canvas.drawCircle(c, r, empty);
    for (var sector = 0; sector < 4; sector++) {
      final start = -math.pi + sector * (math.pi / 2);
      if (unlocked.contains(sector)) {
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r),
          start,
          math.pi / 2,
          true,
          fill,
        );
      }
    }
    // Crosshair dividers (inset to match circle).
    canvas.drawLine(
      Offset(c.dx, c.dy - r),
      Offset(c.dx, c.dy + r),
      outline,
    );
    canvas.drawLine(
      Offset(c.dx - r, c.dy),
      Offset(c.dx + r, c.dy),
      outline,
    );
    canvas.drawCircle(c, r, outline);
  }

  @override
  bool shouldRepaint(covariant _ZonePiePainter oldDelegate) =>
      oldDelegate.unlocked != unlocked;
}


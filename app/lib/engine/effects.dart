import 'combat.dart';
import 'player_action.dart';
import 'siege_engine.dart';
import 'siege_state.dart';

/// Applies a starter star-card effect. Returns false if not implemented / illegal.
bool applyStarEffect({
  required String cardId,
  required PlayStarCard action,
  required SiegeEngineMut mut,
}) {
  switch (cardId) {
    case 'a_new_hope':
      mut.skipNextSpawn = true;
      mut.log('A New Hope: next enemy spawn wave skipped');
      return true;

    case 'reinforcements':
      mut.redrawAllUnitCards();
      mut.log('Reinforcements: unit hand redrawn');
      return true;

    case 'suppressive_fire':
      final id = action.targetEnemyId;
      if (id == null) return false;
      final enemy = mut.enemyById(id);
      if (enemy == null) return false;
      if (enemy.range >= 4) {
        mut.log('Suppressive Fire: ${enemy.unitId} already at outer range');
        return true;
      }
      final destRange = enemy.range + 1;
      final destCount = mut.enemies
          .where(
            (e) =>
                e.instanceId != enemy.instanceId &&
                e.sector == enemy.sector &&
                e.range == destRange,
          )
          .length;
      if (destCount >= mut.maxUnitsPerCoordinate) {
        mut.log(
          'Suppressive Fire: cell full at ${enemy.sector}/$destRange — push blocked',
        );
        return true;
      }
      enemy.range = destRange;
      mut.log('Suppressive Fire: ${enemy.unitId} pushed to range ${enemy.range}');
      return true;

    case 'inner_perimeter':
      for (final e in mut.enemies) {
        if (e.range == 1) {
          e.health -= 2;
          mut.log('Inner Perimeter: ${e.unitId} takes 2');
        }
      }
      mut.removeDeadEnemies(creditKills: true);
      return true;

    case 'bombardment':
      final sector = action.targetSector;
      if (sector == null) return false;
      for (final e in mut.enemies) {
        if (e.sector == sector) {
          e.health -= 2;
          mut.log('Bombardment: ${e.unitId} in sector $sector takes 2');
        }
      }
      mut.removeDeadEnemies(creditKills: true);
      return true;

    case 'ion_blast':
      for (final e in mut.enemies) {
        if (e.range == 1 || e.range == 2) {
          e.health -= 1;
          e.perks.clear();
          e.protectAvailable = false;
          mut.log('Ion Blast: ${e.unitId} takes 1 and loses perks');
        }
      }
      mut.removeDeadEnemies(creditKills: true);
      return true;

    case 'scout_binoculars':
      // Self-replace star draw runs in SiegeEngine after this card leaves hand.
      // Attack-anywhere targeting is a later UX/rules pass.
      mut.log('Scout Binoculars: star self-replaced');
      return true;

    case 'war_veteran':
    case 'elite_training':
    case 'new_orders':
    case 'squad_leader':
      return mut.applyUnitBoostCard(
        cardId,
        targetUnitHandIndex: action.targetUnitHandIndex,
      );

    case 'base_shield':
      return mut.applyBaseShield();

    case 'trap':
      mut.trapArmed = true;
      mut.log('Trap armed');
      return true;

    case 'defection':
      final id = action.targetEnemyId;
      if (id == null) return false;
      final a = mut.enemyById(id);
      if (a == null) return false;
      final partners = mut.enemies
          .where(
            (e) =>
                e.instanceId != a.instanceId &&
                e.sector == a.sector &&
                e.range == a.range,
          )
          .toList();
      if (partners.length != 1) {
        mut.log('Defection: need exactly 2 enemies on the same cell');
        return false;
      }
      final b = partners.first;
      Combatant toCombatant(BoardEnemy e) => Combatant(
            id: e.instanceId,
            attacks: e.attacks,
            firepower: e.firepower,
            evasion: e.evasion,
            health: e.health,
            perks: {...e.perks},
            shieldLayers: e.shieldLayers,
            protectAvailable: e.protectAvailable,
          );
      final ca = toCombatant(a);
      final cb = toCombatant(b);
      final outcome = resolveEngagement(
        player: ca,
        enemy: cb,
        rng: mut.rng,
        critChance: mut.critChance,
        luckCritChance: mut.luckCritChance,
      );
      void writeBack(BoardEnemy e, Combatant c) {
        e.health = c.health;
        e.shieldLayers = c.shieldLayers;
        e.protectAvailable = c.protectAvailable;
        e.perks
          ..clear()
          ..addAll(c.perks);
      }
      writeBack(a, ca);
      writeBack(b, cb);
      // Side A (tapped target) maps to attackerIsPlayer in the swing log.
      mut.engagementSwings = outcome.swings;
      mut.engagementSideAId = a.instanceId;
      mut.engagementSideBId = b.instanceId;
      mut.log(
        'Defection: ${a.unitId} vs ${b.unitId} at '
        '${a.sector}/${a.range}',
      );
      if (outcome.playerDied) {
        mut.log('Defection: ${a.unitId} defeated');
      }
      if (outcome.enemyDied) {
        mut.log('Defection: ${b.unitId} defeated');
      }
      mut.removeDeadEnemies(creditKills: true);
      return true;

    default:
      mut.log('Star card $cardId: no handler');
      return false;
  }
}

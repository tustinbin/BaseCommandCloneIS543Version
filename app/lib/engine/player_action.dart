/// Discrete inputs the UI (or a test driver) sends to [SiegeEngine].
sealed class PlayerAction {
  const PlayerAction();
}

/// Spend a discard point; remove a hand card; immediately draw same kind (exchange).
class DiscardCard extends PlayerAction {
  const DiscardCard({required this.kind, required this.handIndex});

  final HandCardKindRef kind;
  final int handIndex;
}

enum HandCardKindRef { unit, star }

/// Select unit card + enemy on board → resolve engagement; unit leaves hand.
class EngageEnemy extends PlayerAction {
  const EngageEnemy({
    required this.unitHandIndex,
    required this.enemyInstanceId,
  });

  final int unitHandIndex;
  final String enemyInstanceId;
}

/// Play a star card; optional targets when required by the card.
class PlayStarCard extends PlayerAction {
  const PlayStarCard({
    required this.starHandIndex,
    this.targetEnemyId,
    this.targetSector,
    this.targetUnitHandIndex,
  });

  final int starHandIndex;
  final String? targetEnemyId;
  final int? targetSector;

  /// Equip stars: which unit-hand card receives the boost.
  final int? targetUnitHandIndex;
}

class FireCannon extends PlayerAction {
  const FireCannon({required this.enemyInstanceId});

  final String enemyInstanceId;
}

class EndTurn extends PlayerAction {
  const EndTurn();
}

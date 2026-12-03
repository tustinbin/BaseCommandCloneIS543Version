import '../engine/siege_state.dart';

class BattlefieldArgs {
  const BattlefieldArgs({
    required this.siegeId,
    required this.deckEntries,
  });

  final String siegeId;
  final Map<String, int> deckEntries;
}

class ResultsArgs {
  const ResultsArgs({required this.result});

  final SiegeResult result;
}

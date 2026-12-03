import 'siege_state.dart';

/// Provisional score (`invented` for class MVP — tune later).
///
/// Per enemy kill while resolving: add `25 * multiplier` (multiplier updated
/// after the kill). End bonus: `remainingBaseHp * 10 + intactShieldCount * 5`.
/// Multiplier: start 1.0; +0.25 per kill; floor 2.0 at ≥4 kills; floor 3.0 at
/// ≥8 kills; **hard cap 3.0**; ally death −1.0 (min 1.0).
class ScoringTracker {
  static const double maxMultiplier = 3.0;

  double multiplier = 1.0;
  int kills = 0;
  int score = 0;

  void onEnemyKill() {
    kills += 1;
    multiplier += 0.25;
    if (kills >= 8) {
      if (multiplier < 3.0) multiplier = 3.0;
    } else if (kills >= 4) {
      if (multiplier < 2.0) multiplier = 2.0;
    }
    if (multiplier > maxMultiplier) multiplier = maxMultiplier;
    score += (25 * multiplier).round();
  }

  void onAllyDeath() {
    multiplier -= 1.0;
    if (multiplier < 1.0) multiplier = 1.0;
  }

  int finalize({
    required int remainingBaseHp,
    required List<bool> shieldsIntact,
  }) {
    final intact = shieldsIntact.where((s) => s).length;
    return score + remainingBaseHp * 10 + intact * 5;
  }

  int starsFor(int finalScore, Map<int, int> thresholds) {
    var stars = 0;
    final s1 = thresholds[1] ?? 0;
    final s2 = thresholds[2] ?? 0;
    final s3 = thresholds[3] ?? 0;
    if (finalScore >= s1) stars = 1;
    if (finalScore >= s2) stars = 2;
    if (finalScore >= s3) stars = 3;
    return stars;
  }
}

SiegeResult buildResult({
  required bool won,
  required ScoringTracker scoring,
  required SiegeState state,
  required Map<int, int> thresholds,
}) {
  final finalScore = scoring.finalize(
    remainingBaseHp: state.baseHp < 0 ? 0 : state.baseHp,
    shieldsIntact: state.shieldsIntact,
  );
  return SiegeResult(
    won: won,
    score: finalScore,
    stars: scoring.starsFor(finalScore, thresholds),
    kills: scoring.kills,
    remainingBaseHp: state.baseHp < 0 ? 0 : state.baseHp,
  );
}

import 'dart:math';

/// Seeded RNG for deterministic siege tests (shuffle + crit).
class EngineRng {
  EngineRng({int? seed}) : _random = Random(seed);

  final Random _random;

  double nextDouble() => _random.nextDouble();

  int nextInt(int max) => _random.nextInt(max);

  bool chance(double probability) {
    if (probability <= 0) return false;
    if (probability >= 1) return true;
    return _random.nextDouble() < probability;
  }

  void shuffle<T>(List<T> list) {
    for (var i = list.length - 1; i > 0; i--) {
      final j = _random.nextInt(i + 1);
      final tmp = list[i];
      list[i] = list[j];
      list[j] = tmp;
    }
  }
}

import 'dart:math' as math;

import 'package:base_command/engine/board_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('enemy token size is fixed', () {
    expect(BoardLayout.enemyTokenSize, 46.0);
  });

  test('alone sits on sector bisector mid-band', () {
    final layout = BoardLayout(const Size(800, 461.6));
    final alone = layout.position(sector: 2, range: 3);
    final center = layout.cellCenter(sector: 2, range: 3);
    expect(alone, center);
  });

  test('2-stack shares ring rho and stays inside sector wedge', () {
    for (final w in [420.0, 700.0, 1000.0]) {
      final layout = BoardLayout(Size(w, w * 577 / 1000));
      for (var sector = 0; sector < 4; sector++) {
        for (var range = 1; range <= 4; range++) {
          final a = layout.position(
            sector: sector,
            range: range,
            stackIndex: 0,
            stackCount: 2,
          );
          final b = layout.position(
            sector: sector,
            range: range,
            stackIndex: 1,
            stackCount: 2,
          );
          expect((a - b).distance, greaterThan(8));

          final hub = layout.hub;
          final midAng = BoardLayout.midAngle(sector);
          for (final p in [a, b]) {
            final ang = math.atan2(p.dy - hub.dy, p.dx - hub.dx);
            var d = (ang - midAng).abs();
            if (d > math.pi) d = 2 * math.pi - d;
            expect(
              d,
              lessThan(math.pi / 4),
              reason: 'w=$w sector=$sector range=$range crossed gold radial',
            );
          }
        }
      }
    }
  });
}

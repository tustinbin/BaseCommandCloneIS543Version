import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Maps sector (0=NW,1=NE,2=SE,3=SW) × range (1–4) onto the stage image box.
///
/// Placement uses the same **elliptical** (ρ, θ) model as
/// `tooling/generate_board_overlays.py`, so tokens follow the perspective
/// rings instead of sliding in flat screen pixels (which walks pairs onto
/// gold lines / neighboring bands).
///
/// - Alone: sector bisector × mid-band ρ
/// - Pair: same ρ, θ split symmetrically inside the wedge
class BoardLayout {
  BoardLayout(this.size);

  final Size size;

  /// Fixed enemy token edge (layout px). Do not scale with board width.
  static const enemyTokenSize = 46.0;

  // Stage reference (stage_gameboard.png) — matches overlay tooling.
  static const _refW = 1000.0;
  static const _refH = 577.0;
  static const _hubX = 496.0;
  static const _hubY = 235.0;
  static const _rx = 490.0;
  static const _ryN = 234.0;
  static const _ryS = 340.0;

  /// Extra angular pad (radians) beyond the token footprint off each gold radial.
  static const _wedgePad = 0.045;

  /// How far toward the gold radials a pair spreads (1 = to the pad edge).
  static const _pairSpread = 0.86;

  static const hubUv = Offset(_hubX / _refW, _hubY / _refH);

  static const sectorLabels = ['NW', 'NE', 'SE', 'SW'];

  Offset get hub => Offset(hubUv.dx * size.width, hubUv.dy * size.height);

  /// Placement ρ for each range — spread along the spoke so 1→4 read as
  /// separate bands (not bunched hub-ward with R4 only barely in the outer).
  static double rhoForRange(int range) {
    switch (range.clamp(1, 4)) {
      case 1:
        return 0.275; // hub-ward in inner band
      case 2:
        return 0.470;
      case 3:
        return 0.690;
      case 4:
        return 0.915; // deeper into outer band (was ~0.85)
      default:
        return 0.5;
    }
  }

  /// Sector bisector angle (screen atan2 space).
  static double midAngle(int sector) {
    switch (sector.clamp(0, 3)) {
      case 0:
        return -3 * math.pi / 4; // NW
      case 1:
        return -math.pi / 4; // NE
      case 2:
        return math.pi / 4; // SE
      case 3:
        return 3 * math.pi / 4; // SW
      default:
        return 0;
    }
  }

  /// Layout pixel for elliptical (ρ, θ) on the stage.
  Offset elliptical(double angle, double rho) {
    final ry = math.sin(angle) <= 0 ? _ryN : _ryS;
    final x = _hubX + _rx * rho * math.cos(angle);
    final y = _hubY + ry * rho * math.sin(angle);
    return Offset(x / _refW * size.width, y / _refH * size.height);
  }

  /// Solo-only ρ (does not affect 2-stack spoke tuning).
  static double soloRhoFor({required int sector, required int range}) {
    final r = range.clamp(1, 4);
    final s = sector.clamp(0, 3);
    // SE: all alone units a tiny smidge farther from hub.
    if (s == 2) {
      return math.min(0.96, rhoForRange(r) + 0.012);
    }
    // NW / NE solo: R1/R2 a bit farther out, R3 locked, R4 slightly in.
    if (s == 0 || s == 1) {
      switch (r) {
        case 1:
          return 0.343;
        case 2:
          return 0.540;
        case 3:
          return 0.718; // keep as-is
        default:
          return 0.901; // between prior 0.915 and 0.887
      }
    }
    return rhoForRange(r);
  }

  /// Alone / cell-center position.
  Offset cellCenter({required int sector, required int range}) {
    return elliptical(
      midAngle(sector),
      soloRhoFor(sector: sector, range: range),
    );
  }

  /// Half-angle from bisector to a safe pair slot (inside gold radials).
  double _pairHalfAngle({required int sector, required int range}) {
    final rho = rhoForRange(range);
    final mid = midAngle(sector);
    final atMid = elliptical(mid, rho);
    final rPx = (atMid - hub).distance;
    // Angular half-width of the token disc at this ring.
    final tokenHalf = math.atan2(
      enemyTokenSize * 0.42,
      math.max(rPx, 1.0),
    );
    final usable = math.pi / 4 - tokenHalf - _wedgePad;
    return math.max(0.04, usable * _pairSpread);
  }

  /// SE-right / SW-left (toward E–W gold): whole spoke out a bit.
  static const _southEwSpokeRhoBump = 0.04;

  /// Hub-ward tweak for R3/R4 on that SE-right / SW-left spoke.
  static const _southEwSpokeR34Nudge = 0.022;

  /// SE-left / SW-right (toward south axis): R3/R4 barely hub-ward.
  static const _southAxisSpokeR34Nudge = 0.018;

  /// NW-left / NE-right (toward E–W gold): whole spoke farther from hub.
  static const _northEwSpokeRhoBump = 0.045;

  /// After that bump, pull outer bands hub-ward (R4 more than R3).
  static const _northEwSpokeR3Nudge = 0.040;
  static const _northEwSpokeR4Nudge = 0.072;

  /// NW-right / NE-left (toward north axis): whole spoke farther from hub.
  static const _northAxisSpokeRhoBump = 0.055;

  /// Extra out-bump for R1 on that spoke (was sitting on the shield).
  static const _northAxisSpokeR1Extra = 0.035;

  /// NE-left R1 only — barely farther up so the base clears the shield.
  static const _neLeftR1Extra = 0.012;

  /// Farther back for R2 on NW-right / NE-left (R3 stays put).
  static const _northAxisSpokeR2Extra = 0.030;

  /// Angular nudge (radians) toward the N–S gold line for R4 on that spoke.
  static const _northAxisSpokeR4AngleIn = 0.028;

  /// Hub-ward tweak for R4 on NW-right / NE-left.
  static const _northAxisSpokeR4RhoNudge = 0.018;

  Offset position({
    required int sector,
    required int range,
    int stackIndex = 0,
    int stackCount = 1,
  }) {
    final r = range.clamp(1, 4);
    var rho = rhoForRange(r);
    final s = sector.clamp(0, 3);
    final mid = midAngle(s);
    if (stackCount <= 1) {
      return elliptical(mid, soloRhoFor(sector: s, range: r));
    }
    final half = _pairHalfAngle(sector: s, range: r);
    // Spread evenly from mid−half … mid+half (same ρ → stays on the ring).
    final t = (stackIndex / (stackCount - 1)) * 2 - 1; // -1 … +1

    // Spoke identity within each south/north wedge pair.
    final seRight = s == 2 && t < 0; // toward east
    final seLeft = s == 2 && t > 0; // toward south
    final swLeft = s == 3 && t > 0; // toward west
    final swRight = s == 3 && t < 0; // toward south
    final nwLeft = s == 0 && t < 0; // toward west
    final nwRight = s == 0 && t > 0; // toward north
    final neLeft = s == 1 && t < 0; // toward north
    final neRight = s == 1 && t > 0; // toward east

    // Bottom: SE-right / SW-left — keep prior out-bump; R3/R4 already nudged in.
    if (seRight || swLeft) {
      rho = math.min(0.96, rho + _southEwSpokeRhoBump);
      if (r >= 3) rho -= _southEwSpokeR34Nudge;
    }
    // Bottom: SE-left / SW-right — R3/R4 closer to center a tad.
    if ((seLeft || swRight) && r >= 3) {
      rho -= _southAxisSpokeR34Nudge;
    }
    // Top: NW-left / NE-right — all four farther back; R3/R4 closer to hub.
    if (nwLeft || neRight) {
      rho = math.min(0.96, rho + _northEwSpokeRhoBump);
      if (r == 3) rho -= _northEwSpokeR3Nudge;
      if (r == 4) rho -= _northEwSpokeR4Nudge;
    }
    // Top: NW-right / NE-left — shift all back; R1 gets extra (was on the shield).
    var ang = mid + t * half;
    if (nwRight || neLeft) {
      rho = math.min(0.96, rho + _northAxisSpokeRhoBump);
      if (r == 1) {
        rho = math.min(0.96, rho + _northAxisSpokeR1Extra);
        if (neLeft) {
          rho = math.min(0.96, rho + _neLeftR1Extra);
        }
      }
      if (r == 2) {
        rho = math.min(0.96, rho + _northAxisSpokeR2Extra);
      }
      // R3: no further tweak. R4: closer across N–S line + tad hub-ward.
      if (r == 4) {
        ang += nwRight ? _northAxisSpokeR4AngleIn : -_northAxisSpokeR4AngleIn;
        rho -= _northAxisSpokeR4RhoNudge;
      }
    }

    return elliptical(ang, rho);
  }

  /// Hit-test a local point into a quadrant (0=NW…3=SW), or null near the hub.
  int? sectorAt(Offset local) {
    final d = local - hub;
    final minR = math.min(size.width, size.height) * 0.08;
    if (d.distance < minR) return null;
    final a = math.atan2(d.dy, d.dx);
    if (a >= -math.pi && a < -math.pi / 2) return 0; // NW
    if (a >= -math.pi / 2 && a < 0) return 1; // NE
    if (a >= 0 && a < math.pi / 2) return 2; // SE
    return 3; // SW
  }
}

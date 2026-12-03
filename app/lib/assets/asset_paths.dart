/// Bundled paths. Art files keep wiki filenames; UI strings use content JSON names.
abstract final class AssetPaths {
  static const contentManifest = 'assets/content/manifest.json';
  static const logo = 'assets/art/logo/battlefront_base_command.png';
  static const credits = 'assets/art/logo/credits.png';
  static const endor = 'assets/art/backgrounds/endor_background.png';
  static const hoth = 'assets/art/backgrounds/hoth_background.png';
  static const tatooine = 'assets/art/backgrounds/tatooine_background.png';
  static const stage = 'assets/art/gameboard/stage_gameboard.png';
  static const cannon = 'assets/art/gameboard/cannon_gameboard.png';
  /// HUD dish (processed from [ui/sources/dish.png], white on transparent).
  static const hudCannonIcon = 'assets/art/ui/hud_cannon_icon.png';
  /// HUD Rebel crest (processed from [ui/sources/rebellion.png], white on transparent).
  static const hudRebelIcon = 'assets/art/ui/hud_rebel_icon.png';
  /// Cropped trap star-card glyph (no card chrome).
  static const trapIcon = 'assets/art/star_cards/trap_icon.png';
  static const emptyStarSlot =
      'assets/art/gameboard/emptystarcardslot_gameboard.png';
  static const emptyUnitSlot =
      'assets/art/gameboard/emptyunitslot_gameboard.png';

  /// Directional base shields (same canvas as [cannon]; 0=NW … 3=SW).
  static const shieldNw = 'assets/art/gameboard/shield_nw.png';
  static const shieldNe = 'assets/art/gameboard/shield_ne.png';
  static const shieldSe = 'assets/art/gameboard/shield_se.png';
  static const shieldSw = 'assets/art/gameboard/shield_sw.png';
  static const shieldOverNw = 'assets/art/gameboard/shield_over_nw.png';
  static const shieldOverNe = 'assets/art/gameboard/shield_over_ne.png';
  static const shieldOverSe = 'assets/art/gameboard/shield_over_se.png';
  static const shieldOverSw = 'assets/art/gameboard/shield_over_sw.png';

  static const shieldIntact = [
    shieldNw,
    shieldNe,
    shieldSe,
    shieldSw,
  ];

  static const shieldOvercharged = [
    shieldOverNw,
    shieldOverNe,
    shieldOverSe,
    shieldOverSw,
  ];

  /// Stage-sized (1000×577) highlight layers — stack with [BoxFit.fill] over [stage].
  static const overlayRange1 =
      'assets/art/gameboard/overlay_range_1.png';
  static const overlayRange2 =
      'assets/art/gameboard/overlay_range_2.png';
  static const overlayRange3 =
      'assets/art/gameboard/overlay_range_3.png';
  static const overlayRange4 =
      'assets/art/gameboard/overlay_range_4.png';
  static const overlaySectorNw =
      'assets/art/gameboard/overlay_sector_nw.png';
  static const overlaySectorNe =
      'assets/art/gameboard/overlay_sector_ne.png';
  static const overlaySectorSe =
      'assets/art/gameboard/overlay_sector_se.png';
  static const overlaySectorSw =
      'assets/art/gameboard/overlay_sector_sw.png';

  static const overlayRanges = [
    overlayRange1,
    overlayRange2,
    overlayRange3,
    overlayRange4,
  ];

  /// Index = sector 0=NW … 3=SW.
  static const overlaySectors = [
    overlaySectorNw,
    overlaySectorNe,
    overlaySectorSe,
    overlaySectorSw,
  ];
}

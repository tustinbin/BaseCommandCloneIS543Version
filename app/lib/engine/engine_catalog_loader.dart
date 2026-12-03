import 'package:flutter/services.dart';

import 'engine_catalog.dart';

/// Loads [EngineCatalog] from Flutter assets (bible JSON junction).
Future<EngineCatalog> loadEngineCatalogFromAssets() async {
  final tunables = await rootBundle.loadString('assets/content/tunables.json');
  final sieges = await rootBundle.loadString('assets/content/sieges.json');
  final units = await rootBundle.loadString('assets/content/units.json');
  return EngineCatalog.fromJsonStrings(
    tunablesJson: tunables,
    siegesJson: sieges,
    unitsJson: units,
  );
}

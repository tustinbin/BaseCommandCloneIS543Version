import 'package:material_ui/material_ui.dart';

import '../assets/art_lookup.dart';
import '../assets/asset_paths.dart';
import '../engine/engine_catalog.dart';
import '../engine/engine_catalog_loader.dart';
import '../router.dart';
import '../services/progression_service.dart';
import '../state/session_scope.dart';
import '../widgets/chrome_panel.dart';
import '../widgets/planet_backdrop.dart';
import 'siege_route_args.dart';

class BriefingScreen extends StatelessWidget {
  const BriefingScreen({super.key, this.siegeId = 'siege_01'});

  final String siegeId;

  Future<void> _deploy(BuildContext context) async {
    final progression = SessionScope.of(context);
    final uid = progression.currentUser?.uid;
    if (uid == null) return;

    final decks = await progression.decksStream(uid).first;
    DeckSummary? active;
    for (final d in decks) {
      if (d.isActive) {
        active = d;
        break;
      }
    }
    if (!context.mounted) return;

    if (active == null || active.cardCount != 24) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Deck not ready'),
          content: Text(
            active == null
                ? 'No active deck. Set one in Decks.'
                : 'Active deck has ${active.cardCount}/24 cards. '
                    'Sieges need a full 24-card deck.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.of(context).pushNamedAndRemoveUntil(
                  AppRoutes.hub,
                  (route) => false,
                );
                // Hub opens on Home (page 1); user swipes to Decks.
              },
              child: const Text('Go to Decks'),
            ),
          ],
        ),
      );
      return;
    }

    Navigator.of(context).pushReplacementNamed(
      AppRoutes.battlefield,
      arguments: BattlefieldArgs(
        siegeId: siegeId,
        deckEntries: Map<String, int>.from(active.entries),
      ),
    );
  }

  Future<({EngineCatalog catalog, ArtLookup art})> _load() async {
    final catalog = await loadEngineCatalogFromAssets();
    final art = await ArtLookup.load();
    return (catalog: catalog, art: art);
  }

  /// Unique enemy ids in first-appearance order from the spawn script.
  static List<String> _enemyRoster(SiegeDef siege) {
    final seen = <String>{};
    final out = <String>[];
    for (final e in siege.spawnScript) {
      if (seen.add(e.unitId)) out.add(e.unitId);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PlanetBackdrop(
        assetPath: AssetPaths.endor,
        blur: true,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FutureBuilder(
              future: _load(),
              builder: (context, snap) {
                final data = snap.data;
                final siege = data?.catalog.sieges[siegeId];
                final pots = siege == null
                    ? '…'
                    : '★ ${siege.starScoreThresholds[1]} pts → '
                        'pots TBD in Results · '
                        '★★ ${siege.starScoreThresholds[2]} · '
                        '★★★ ${siege.starScoreThresholds[3]}';
                final roster = siege == null ? const <String>[] : _enemyRoster(siege);
                final names = <String>[];
                for (final id in roster) {
                  names.add(data?.catalog.enemyUnits[id]?.name ?? id);
                }

                return Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: ChromePanel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              siege?.name ?? 'SIEGE 01',
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Defend the outpost. Clear the approaching force '
                              'before they breach the base.',
                            ),
                            const Spacer(),
                            Text(
                              'Score thresholds: $pots',
                              style: const TextStyle(fontSize: 13),
                            ),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: () => _deploy(context),
                              child: const Text('DEPLOY'),
                            ),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Back'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 2,
                      child: ChromePanel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'ENEMY FORCE',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              names.isEmpty
                                  ? 'Loading…'
                                  : names.join(' · '),
                              style: const TextStyle(
                                fontSize: 12,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Expanded(
                              child: snap.connectionState !=
                                      ConnectionState.done
                                  ? const Center(
                                      child: CircularProgressIndicator(),
                                    )
                                  : _EnemyForceGrid(
                                      unitIds: roster,
                                      catalog: data!.catalog,
                                      art: data.art,
                                    ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Need active deck 24/24',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white.withValues(alpha: 0.7),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _EnemyForceGrid extends StatelessWidget {
  const _EnemyForceGrid({
    required this.unitIds,
    required this.catalog,
    required this.art,
  });

  final List<String> unitIds;
  final EngineCatalog catalog;
  final ArtLookup art;

  @override
  Widget build(BuildContext context) {
    if (unitIds.isEmpty) {
      return const Text('No enemies scripted.');
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 220 ? 3 : 2;
        return GridView.builder(
          padding: EdgeInsets.zero,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.72,
          ),
          itemCount: unitIds.length,
          itemBuilder: (context, i) {
            final id = unitIds[i];
            final name = catalog.enemyUnits[id]?.name ?? id;
            final model = art.modelFor(id);
            return Column(
              children: [
                Expanded(
                  child: model == null
                      ? const Icon(Icons.person, size: 40)
                      : Image.asset(
                          model,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                        ),
                ),
                const SizedBox(height: 4),
                Text(
                  name,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    height: 1.1,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

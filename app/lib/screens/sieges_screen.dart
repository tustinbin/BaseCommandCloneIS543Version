import 'package:material_ui/material_ui.dart';

import '../assets/asset_paths.dart';
import '../router.dart';
import '../widgets/chrome_panel.dart';
import '../widgets/planet_backdrop.dart';

class SiegesScreen extends StatelessWidget {
  const SiegesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final missions = [
      (
        title: 'Siege 01 — Easy',
        bg: AssetPaths.endor,
        siegeId: 'siege_01',
        locked: false,
      ),
      (
        title: 'Crisis Situation — Hard',
        bg: AssetPaths.hoth,
        siegeId: 'siege_crisis',
        locked: false,
      ),
      (
        title: 'Spacing Test — 2-per-cell',
        bg: AssetPaths.tatooine,
        siegeId: 'siege_spacing',
        locked: false,
      ),
      (
        title: 'Solo Placement — 1-per-cell',
        bg: AssetPaths.endor,
        siegeId: 'siege_solo',
        locked: false,
      ),
    ];

    return Scaffold(
      body: PlanetBackdrop(
        assetPath: AssetPaths.endor,
        blur: true,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back),
                    ),
                    const Text(
                      'SIEGES',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.separated(
                    itemCount: missions.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final m = missions[index];
                      return ChromePanel(
                        padding: EdgeInsets.zero,
                        child: SizedBox(
                          height: 110,
                          child: Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: Image.asset(m.bg, fit: BoxFit.cover),
                              ),
                              Expanded(
                                flex: 3,
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Row(
                                    children: [
                                      Expanded(child: Text(m.title)),
                                      FilledButton(
                                        onPressed: m.locked
                                            ? null
                                            : () {
                                                Navigator.of(context)
                                                    .pushNamed(
                                                  AppRoutes.briefing,
                                                  arguments: m.siegeId,
                                                );
                                              },
                                        child: const Text('START'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

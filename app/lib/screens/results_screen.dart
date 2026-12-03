import 'package:material_ui/material_ui.dart';

import '../assets/asset_paths.dart';
import '../router.dart';
import '../widgets/chrome_panel.dart';
import '../widgets/planet_backdrop.dart';
import 'siege_route_args.dart';

class ResultsScreen extends StatelessWidget {
  const ResultsScreen({super.key, this.args});

  final ResultsArgs? args;

  @override
  Widget build(BuildContext context) {
    final result = args?.result;
    final won = result?.won ?? false;
    final score = result?.score ?? 0;
    final stars = result?.stars ?? 0;

    return Scaffold(
      body: PlanetBackdrop(
        assetPath: AssetPaths.endor,
        blur: true,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ChromePanel(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    won ? 'VICTORY' : 'DEFEAT',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Score $score\n'
                    'Stars ${'★' * stars}${'☆' * (3 - stars)}\n'
                    'Kills ${result?.kills ?? 0} · Base HP ${result?.remainingBaseHp ?? 0}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(height: 1.45),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Rewards / leaderboard ship in a later ticket.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.65),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () {
                      Navigator.of(context).pushNamedAndRemoveUntil(
                        AppRoutes.hub,
                        (route) => false,
                      );
                    },
                    child: const Text('QUIT'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () {
                      Navigator.of(context)
                          .pushReplacementNamed(AppRoutes.briefing);
                    },
                    child: const Text('RESTART'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () {
                      Navigator.of(context)
                          .pushReplacementNamed(AppRoutes.sieges);
                    },
                    child: const Text('NEXT'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

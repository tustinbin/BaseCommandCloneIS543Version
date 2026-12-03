import 'package:material_ui/material_ui.dart';

import '../assets/asset_paths.dart';
import '../router.dart';
import '../services/progression_service.dart';
import '../state/session_scope.dart';
import '../widgets/chrome_panel.dart';
import '../widgets/planet_backdrop.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final progression = SessionScope.of(context);
    final short = MediaQuery.sizeOf(context).height < 420;
    final gap = short ? 8.0 : 10.0;

    return PlanetBackdrop(
      assetPath: AssetPaths.endor,
      child: StreamBuilder<PlayerProfile?>(
        stream: progression.profileStream(),
        builder: (context, snap) {
          final profile = snap.data;
          final name = profile?.commanderName ?? '…';
          final credits = profile?.currency;

          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 5,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: ChromePanel(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 220),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Commander $name',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (credits != null) ...[
                              const SizedBox(height: 6),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Image.asset(
                                    AssetPaths.credits,
                                    width: 20,
                                    height: 20,
                                  ),
                                  const SizedBox(width: 6),
                                  Text('$credits'),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 4,
                  child: ChromePanel(
                    padding: EdgeInsets.all(short ? 12 : 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'BASE COMMAND',
                          style: TextStyle(
                            fontSize: short ? 22 : 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const Spacer(),
                        FilledButton(
                          onPressed: () {
                            Navigator.of(context)
                                .pushNamed(AppRoutes.briefing);
                          },
                          child: const Text('START SIEGE'),
                        ),
                        SizedBox(height: gap),
                        OutlinedButton(
                          onPressed: () {
                            Navigator.of(context).pushNamed(AppRoutes.sieges);
                          },
                          child: const Text('ALL SIEGES'),
                        ),
                        SizedBox(height: gap),
                        OutlinedButton(
                          onPressed: () {
                            Navigator.of(context)
                                .pushNamed(AppRoutes.leaderboard);
                          },
                          child: const Text('LEADERBOARD'),
                        ),
                        SizedBox(height: gap),
                        TextButton(
                          onPressed: () => progression.signOut(),
                          child: const Text('Sign out'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

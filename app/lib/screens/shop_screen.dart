import 'package:material_ui/material_ui.dart';

import '../assets/asset_paths.dart';
import '../content/content_catalog.dart';
import '../services/progression_service.dart';
import '../state/session_scope.dart';
import '../widgets/chrome_panel.dart';
import '../widgets/planet_backdrop.dart';
import '../widgets/star_card_detail_dialog.dart';
import '../widgets/star_card_tile.dart';

enum _ShopFilter { available, owned }

class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  _ShopFilter _filter = _ShopFilter.available;
  /// Owned tab: hide starter/default cards (show purchases only).
  bool _ownedBoughtOnly = false;

  static const _pillHeight = 30.0;
  static const _pillPad = EdgeInsets.symmetric(horizontal: 10, vertical: 0);
  static const _pillText = TextStyle(fontSize: 12, fontWeight: FontWeight.w600);

  List<({String label, List<StarCardDef> cards})> _groupedSections(
    List<StarCardDef> cards,
  ) {
    final byCat = <String, List<StarCardDef>>{};
    for (final card in cards) {
      byCat.putIfAbsent(card.category, () => []).add(card);
    }
    for (final list in byCat.values) {
      list.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
    }
    final keys = byCat.keys.toList()
      ..sort((a, b) {
        final la = byCat[a]!.first.categoryLabel;
        final lb = byCat[b]!.first.categoryLabel;
        return la.toLowerCase().compareTo(lb.toLowerCase());
      });
    return [
      for (final k in keys)
        (label: byCat[k]!.first.categoryLabel, cards: byCat[k]!),
    ];
  }

  Future<void> _openCard({
    required StarCardDef card,
    required bool owned,
    required PlayerProfile profile,
    required ProgressionService progression,
  }) async {
    final catalog = ContentCatalog.instance;
    final purchased = await showShopCardDetailDialog(
      context: context,
      def: card,
      artPath: catalog.artFor(card.id),
      owned: owned,
      onBuy: owned
          ? null
          : () => progression.purchaseCard(
                profile: profile,
                starCardId: card.id,
              ),
    );
    if (!mounted) return;
    if (purchased) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Purchased ${card.name}')),
      );
    }
  }

  Future<void> _confirmReset(
    BuildContext context,
    ProgressionService progression,
    PlayerProfile profile,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('DEV: Reset purchases?'),
        content: const Text(
          'Owned cards return to starters only. '
          'Non-starters are removed from decks. '
          'Credits reset to demo balance.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await progression.resetPurchases(profile);
    }
  }

  @override
  Widget build(BuildContext context) {
    final progression = SessionScope.of(context);
    final catalog = ContentCatalog.instance;
    final pillStyle = ButtonStyle(
      visualDensity: VisualDensity.compact,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      minimumSize: const WidgetStatePropertyAll(Size(0, _pillHeight)),
      fixedSize: const WidgetStatePropertyAll(Size.fromHeight(_pillHeight)),
      padding: const WidgetStatePropertyAll(_pillPad),
      textStyle: const WidgetStatePropertyAll(_pillText),
      shape: const WidgetStatePropertyAll(StadiumBorder()),
    );

    return PlanetBackdrop(
      assetPath: AssetPaths.hoth,
      blur: true,
      child: StreamBuilder<PlayerProfile?>(
        stream: progression.profileStream(),
        builder: (context, snap) {
          final profile = snap.data;
          final ownedIds = profile?.ownedCardIds.toSet() ?? {};
          final credits = profile?.currency ?? 0;

          final all = catalog.starCards.values.toList();
          final visible = all.where((c) {
            final isOwned = ownedIds.contains(c.id);
            if (_filter == _ShopFilter.available) return !isOwned;
            if (!isOwned) return false;
            if (_ownedBoughtOnly && c.starter) return false;
            return true;
          }).toList();
          final sections = _groupedSections(visible);

          return SafeArea(
            left: false,
            right: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 36,
                    child: Row(
                      children: [
                        const Text(
                          'STAR CARD SHOP',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Image.asset(
                          AssetPaths.credits,
                          width: 22,
                          height: 22,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '$credits',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        // Always reserve width so Available/Owned doesn't shift.
                        Visibility(
                          visible: _filter == _ShopFilter.owned,
                          maintainSize: true,
                          maintainAnimation: true,
                          maintainState: true,
                          child: Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: SizedBox(
                              height: _pillHeight,
                              child: FilterChip(
                                label: const Text('Bought only'),
                                selected: _ownedBoughtOnly,
                                onSelected: (v) =>
                                    setState(() => _ownedBoughtOnly = v),
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                labelStyle: _pillText,
                                padding: _pillPad,
                              ),
                            ),
                          ),
                        ),
                        SegmentedButton<_ShopFilter>(
                          style: pillStyle,
                          segments: const [
                            ButtonSegment(
                              value: _ShopFilter.available,
                              label: Text('Available'),
                            ),
                            ButtonSegment(
                              value: _ShopFilter.owned,
                              label: Text('Owned'),
                            ),
                          ],
                          selected: {_filter},
                          onSelectionChanged: (s) =>
                              setState(() => _filter = s.first),
                          showSelectedIcon: false,
                        ),
                        if (profile != null) ...[
                          const SizedBox(width: 6),
                          SizedBox(
                            height: _pillHeight,
                            child: OutlinedButton(
                              onPressed: () => _confirmReset(
                                context,
                                progression,
                                profile,
                              ),
                              style: pillStyle,
                              child: const Text('DEV RESET'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: ChromePanel(
                      padding: const EdgeInsets.all(10),
                      child: sections.isEmpty
                          ? Center(
                              child: Text(
                                _filter == _ShopFilter.owned
                                    ? (_ownedBoughtOnly
                                        ? 'No purchased cards yet.'
                                        : 'No owned cards yet.')
                                    : 'Nothing left to buy — nice.',
                                textAlign: TextAlign.center,
                              ),
                            )
                          : LayoutBuilder(
                              builder: (context, constraints) {
                                final cols = constraints.maxWidth >= 900
                                    ? 5
                                    : constraints.maxWidth >= 600
                                        ? 4
                                        : 3;
                                return CustomScrollView(
                                  slivers: [
                                    for (final section in sections) ...[
                                      SliverToBoxAdapter(
                                        child: Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                            2,
                                            12,
                                            2,
                                            6,
                                          ),
                                          child: Text(
                                            section.label,
                                            style: const TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.4,
                                            ),
                                          ),
                                        ),
                                      ),
                                      SliverGrid(
                                        gridDelegate:
                                            SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: cols,
                                          mainAxisSpacing: 8,
                                          crossAxisSpacing: 8,
                                          childAspectRatio: 0.72,
                                        ),
                                        delegate: SliverChildBuilderDelegate(
                                          (context, index) {
                                            final card =
                                                section.cards[index];
                                            final isOwned =
                                                ownedIds.contains(card.id);
                                            return StarCardTile(
                                              name: card.name,
                                              artPath:
                                                  catalog.artFor(card.id),
                                              subtitle: _filter ==
                                                      _ShopFilter.available
                                                  ? '${card.effectiveShopPrice}'
                                                  : null,
                                              onTap: profile == null
                                                  ? () {}
                                                  : () => _openCard(
                                                        card: card,
                                                        owned: isOwned,
                                                        profile: profile,
                                                        progression:
                                                            progression,
                                                      ),
                                            );
                                          },
                                          childCount: section.cards.length,
                                        ),
                                      ),
                                    ],
                                  ],
                                );
                              },
                            ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

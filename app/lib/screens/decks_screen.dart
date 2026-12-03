import 'package:material_ui/material_ui.dart';

import '../assets/asset_paths.dart';
import '../content/content_catalog.dart';
import '../router.dart';
import '../services/progression_service.dart';
import '../state/session_scope.dart';
import '../widgets/chrome_panel.dart';
import '../widgets/planet_backdrop.dart';

class _NameDeckDialog extends StatefulWidget {
  const _NameDeckDialog({
    required this.initialName,
    this.title = 'Name deck',
  });

  final String initialName;
  final String title;

  @override
  State<_NameDeckDialog> createState() => _NameDeckDialogState();
}

class _NameDeckDialogState extends State<_NameDeckDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'Deck name',
          border: OutlineInputBorder(),
        ),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class DecksScreen extends StatelessWidget {
  const DecksScreen({super.key});

  Future<void> _renameDeck(
    BuildContext context, {
    required ProgressionService progression,
    required PlayerProfile profile,
    required DeckSummary deck,
  }) async {
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => _NameDeckDialog(
        initialName: deck.name,
        title: 'Rename deck',
      ),
    );
    if (name == null || !context.mounted) return;
    try {
      await progression.renameDeck(
        uid: profile.uid,
        deckId: deck.id,
        name: name,
        isStarter: deck.isStarter,
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    }
  }

  Future<void> _createDeck(
    BuildContext context, {
    required ProgressionService progression,
    required PlayerProfile profile,
    required List<DeckSummary> decks,
  }) async {
    final mode = await showDialog<_NewDeckMode>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New deck'),
        content: const Text('Start empty, or copy cards from a deck you already have?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, _NewDeckMode.scratch),
            child: const Text('From scratch'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, _NewDeckMode.clone),
            child: const Text('Clone deck'),
          ),
        ],
      ),
    );
    if (mode == null || !context.mounted) return;

    Map<String, int> entries = const {};
    var suggestedName = 'Custom Deck';

    if (mode == _NewDeckMode.clone) {
      if (decks.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No decks available to clone')),
        );
        return;
      }
      final source = await showDialog<DeckSummary>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Clone which deck?'),
          children: [
            for (final deck in decks)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, deck),
                child: Text(
                  '${deck.name} (${deck.cardCount}/24)'
                  '${deck.isStarter ? ' · Starter' : ''}',
                ),
              ),
          ],
        ),
      );
      if (source == null || !context.mounted) return;
      entries = Map<String, int>.from(source.entries);
      if (entries.isEmpty && source.isStarter) {
        entries = {
          for (final e in ContentCatalog.instance.defaultStarterDeck)
            e.starCardId: e.quantity,
        };
      }
      suggestedName = '${source.name} Copy';
    }

    if (!context.mounted) return;
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => _NameDeckDialog(
        initialName: suggestedName,
        title: 'Name your deck',
      ),
    );
    if (name == null || !context.mounted) return;

    try {
      await progression.createDeck(
        uid: profile.uid,
        name: name,
        entries: entries,
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final progression = SessionScope.of(context);
    final catalog = ContentCatalog.instance;

    return PlanetBackdrop(
      assetPath: AssetPaths.endor,
      blur: true,
      child: StreamBuilder<PlayerProfile?>(
        stream: progression.profileStream(),
        builder: (context, profileSnap) {
          final profile = profileSnap.data;
          if (profile == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return StreamBuilder<List<DeckSummary>>(
            stream: progression.decksStream(profile.uid),
            builder: (context, deckSnap) {
              final decks = deckSnap.data ?? const [];
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'DECKS',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const Spacer(),
                        FilledButton(
                          onPressed: () => _createDeck(
                            context,
                            progression: progression,
                            profile: profile,
                            decks: decks,
                          ),
                          child: const Text('NEW DECK'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: decks.isEmpty
                          ? const Center(child: Text('No decks yet'))
                          : _DecksList(
                              decks: decks,
                              catalog: catalog,
                              profile: profile,
                              progression: progression,
                              onRename: (deck) => _renameDeck(
                                context,
                                progression: progression,
                                profile: profile,
                                deck: deck,
                              ),
                            ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

enum _NewDeckMode { scratch, clone }

class _DecksList extends StatelessWidget {
  const _DecksList({
    required this.decks,
    required this.catalog,
    required this.profile,
    required this.progression,
    required this.onRename,
  });

  final List<DeckSummary> decks;
  final ContentCatalog catalog;
  final PlayerProfile profile;
  final ProgressionService progression;
  final ValueChanged<DeckSummary> onRename;

  @override
  Widget build(BuildContext context) {
    DeckSummary? active;
    final others = <DeckSummary>[];
    for (final d in decks) {
      if (d.isActive && active == null) {
        active = d;
      } else {
        others.add(d);
      }
    }
    // Fallback if isActive flags drifted: use profile.activeDeckId.
    if (active == null && profile.activeDeckId != null) {
      final i = others.indexWhere((d) => d.id == profile.activeDeckId);
      if (i >= 0) active = others.removeAt(i);
    }

    return ListView(
      children: [
        if (active != null) ...[
          const _SectionLabel('Active'),
          const SizedBox(height: 8),
          _DeckRow(
            deck: active,
            catalog: catalog,
            profile: profile,
            progression: progression,
            onRename: onRename,
          ),
          if (others.isNotEmpty) ...[
            const SizedBox(height: 18),
            const _SectionLabel('Other decks'),
            const SizedBox(height: 8),
          ],
        ],
        for (var i = 0; i < others.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _DeckRow(
            deck: others[i],
            catalog: catalog,
            profile: profile,
            progression: progression,
            onRename: onRename,
          ),
        ],
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
        color: Colors.white.withValues(alpha: 0.7),
      ),
    );
  }
}

class _DeckRow extends StatelessWidget {
  const _DeckRow({
    required this.deck,
    required this.catalog,
    required this.profile,
    required this.progression,
    required this.onRename,
  });

  final DeckSummary deck;
  final ContentCatalog catalog;
  final PlayerProfile profile;
  final ProgressionService progression;
  final ValueChanged<DeckSummary> onRename;

  @override
  Widget build(BuildContext context) {
    final thumbs = deck
        .previewCardIds(count: 3)
        .map((id) => catalog.artFor(id))
        .whereType<String>()
        .toList();

    return ChromePanel(
      emphasized: deck.isActive,
      child: Row(
        children: [
          SizedBox(
            height: 72,
            width: 168,
            child: thumbs.isEmpty
                ? Image.asset(
                    AssetPaths.emptyStarSlot,
                    fit: BoxFit.contain,
                  )
                : Row(
                    children: [
                      for (var i = 0; i < thumbs.length; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: Image.asset(
                            thumbs[i],
                            fit: BoxFit.contain,
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        deck.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (deck.isActive) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.45),
                          ),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'ACTIVE',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  '${deck.cardCount} / 24'
                  '${deck.isStarter ? ' · Locked' : ''}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0x99FFFFFF),
                  ),
                ),
              ],
            ),
          ),
          if (!deck.isActive)
            TextButton(
              onPressed: () => progression.setActiveDeck(
                uid: profile.uid,
                deckId: deck.id,
              ),
              child: const Text('SET ACTIVE'),
            ),
          if (deck.isStarter)
            OutlinedButton(
              onPressed: () {
                Navigator.of(context).pushNamed(
                  AppRoutes.deckEditor,
                  arguments: deck.id,
                );
              },
              child: const Text('VIEW'),
            )
          else ...[
            TextButton(
              onPressed: () => onRename(deck),
              child: const Text('RENAME'),
            ),
            OutlinedButton(
              onPressed: () {
                Navigator.of(context).pushNamed(
                  AppRoutes.deckEditor,
                  arguments: deck.id,
                );
              },
              child: const Text('EDIT'),
            ),
            IconButton(
              onPressed: () async {
                try {
                  await progression.deleteDeck(
                    uid: profile.uid,
                    deckId: deck.id,
                    activeDeckId: profile.activeDeckId,
                    isStarter: deck.isStarter,
                  );
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('$e')),
                    );
                  }
                }
              },
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ],
      ),
    );
  }
}

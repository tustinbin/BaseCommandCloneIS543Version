import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../assets/asset_paths.dart';
import '../content/content_catalog.dart';
import '../state/session_scope.dart';
import '../widgets/chrome_panel.dart';
import '../widgets/planet_backdrop.dart';
import '../widgets/star_card_detail_dialog.dart';
import '../widgets/star_card_tile.dart';

enum _DeckFilter { inDeck, collection }

class DeckEditorScreen extends StatefulWidget {
  const DeckEditorScreen({super.key, required this.deckId});

  final String deckId;

  @override
  State<DeckEditorScreen> createState() => _DeckEditorScreenState();
}

class _DeckEditorScreenState extends State<DeckEditorScreen> {
  Map<String, int> _entries = {};
  Map<String, int> _initialEntries = {};
  bool _loaded = false;
  bool _saving = false;
  bool _readOnly = false;
  String? _error;
  _DeckFilter _filter = _DeckFilter.inDeck;

  bool get _isDirty {
    if (_entries.length != _initialEntries.length) return true;
    for (final e in _entries.entries) {
      if (_initialEntries[e.key] != e.value) return true;
    }
    for (final e in _initialEntries.entries) {
      if ((_entries[e.key] ?? 0) != e.value) return true;
    }
    return false;
  }

  int get _deckTotal => _entries.values.fold<int>(0, (a, b) => a + b);

  Map<String, int> _copyEntries(Map<String, int> src) =>
      Map<String, int>.from(src);

  Future<bool> _confirmDiscard() async {
    if (!_isDirty) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text(
          'You have unsaved changes. Leave without saving?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _handleDiscard() async {
    if (_readOnly) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    if (!await _confirmDiscard()) return;
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  void _handleBack() {
    if (_readOnly) {
      Navigator.of(context).pop();
      return;
    }
    _handleDiscard();
  }

  Future<void> _confirmClear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear deck?'),
        content: const Text(
          'Remove all cards from this deck? You still need Save & Exit to persist.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      setState(() => _entries = {});
    }
  }

  void _addCard(String id, int maxCopies) {
    final have = _entries[id] ?? 0;
    if (have >= maxCopies || _deckTotal >= 24) return;
    setState(() => _entries[id] = have + 1);
  }

  void _removeCard(String id) {
    final have = _entries[id] ?? 0;
    if (have <= 0) return;
    setState(() {
      final next = have - 1;
      if (next <= 0) {
        _entries.remove(id);
      } else {
        _entries[id] = next;
      }
    });
  }

  Future<void> _openDetail(String id) async {
    final catalog = ContentCatalog.instance;
    final def = catalog.starCards[id];
    if (def == null) return;
    await showStarCardDetailDialog(
      context: context,
      def: def,
      artPath: catalog.artFor(id),
      quantity: _entries[id] ?? 0,
      deckTotal: _deckTotal,
      readOnly: _readOnly,
      onAdd: _readOnly ? null : () => _addCard(id, def.maxCopies),
      onRemove: _readOnly ? null : () => _removeCard(id),
    );
  }

  List<String> _visibleIds(List<String> owned) {
    if (_filter == _DeckFilter.inDeck) {
      return _entries.entries
          .where((e) => e.value > 0)
          .map((e) => e.key)
          .toList();
    }
    return List<String>.from(owned);
  }

  /// Groups visible ids by category; categories A–Z, cards A–Z within.
  List<({String label, List<String> ids})> _groupedSections(
    List<String> ids,
    ContentCatalog catalog,
  ) {
    final byCat = <String, List<String>>{};
    for (final id in ids) {
      final cat = catalog.starCards[id]?.category ?? 'other';
      byCat.putIfAbsent(cat, () => []).add(id);
    }
    for (final list in byCat.values) {
      list.sort((a, b) {
        final na = catalog.starCards[a]?.name ?? a;
        final nb = catalog.starCards[b]?.name ?? b;
        return na.toLowerCase().compareTo(nb.toLowerCase());
      });
    }
    final keys = byCat.keys.toList()
      ..sort((a, b) {
        final la = catalog.starCards[byCat[a]!.first]?.categoryLabel ?? a;
        final lb = catalog.starCards[byCat[b]!.first]?.categoryLabel ?? b;
        return la.toLowerCase().compareTo(lb.toLowerCase());
      });
    return [
      for (final k in keys)
        (
          label: catalog.starCards[byCat[k]!.first]?.categoryLabel ?? k,
          ids: byCat[k]!,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final progression = SessionScope.of(context);
    final catalog = ContentCatalog.instance;
    final uid = progression.currentUser?.uid;
    if (uid == null) {
      return const Scaffold(body: Center(child: Text('Not signed in')));
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_readOnly) {
          if (mounted) Navigator.of(context).pop();
          return;
        }
        await _handleDiscard();
      },
      child: Scaffold(
        body: PlanetBackdrop(
          assetPath: AssetPaths.hoth,
          blur: true,
          child: StreamBuilder(
            stream: progression.profileStream(),
            builder: (context, profileSnap) {
              final profile = profileSnap.data;
              if (profile == null) {
                return const Center(child: CircularProgressIndicator());
              }
              return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('users')
                    .doc(uid)
                    .collection('decks')
                    .doc(widget.deckId)
                    .snapshots(),
                builder: (context, deckSnap) {
                  if (!deckSnap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final data = deckSnap.data!.data();
                  if (data == null) {
                    return const Center(child: Text('Deck missing'));
                  }
                  final isStarter =
                      (data['isStarter'] as bool? ?? false) ||
                          (data['name'] as String? ?? '') == 'Starter Deck';
                  if (!_loaded) {
                    _readOnly = isStarter;
                    if (isStarter) _filter = _DeckFilter.inDeck;
                    if (isStarter) {
                      _entries = catalog.canonicalStarterEntries;
                      // Heal Firestore if this account was edited pre-lock.
                      progression.repairStarterDeckIfNeeded(
                        uid: uid,
                        deckId: widget.deckId,
                        data: data,
                      );
                    } else {
                      final raw =
                          (data['entries'] as Map<String, dynamic>?) ?? {};
                      _entries = raw.map(
                        (k, v) => MapEntry(k, (v as num).toInt()),
                      );
                    }
                    _initialEntries = _copyEntries(_entries);
                    _loaded = true;
                  }

                  final owned = profile.ownedCardIds;
                  final ids = _visibleIds(owned);
                  final count = _deckTotal;

                  final sections = _groupedSections(ids, catalog);

                  // Horizontal SafeArea was leaving a large right gap on
                  // landscape / web; we inset both sides ourselves.
                  return SafeArea(
                    left: false,
                    right: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _TopBar(
                            deckName: data['name'] as String? ?? 'Deck',
                            count: count,
                            saving: _saving,
                            readOnly: _readOnly,
                            filter: _filter,
                            showClear: !_readOnly &&
                                _filter == _DeckFilter.inDeck &&
                                count > 0,
                            onBack: _handleBack,
                            onDiscard: _handleDiscard,
                            onFilterChanged: (f) =>
                                setState(() => _filter = f),
                            onClear: _confirmClear,
                            onSaveExit: () async {
                              setState(() {
                                _saving = true;
                                _error = null;
                              });
                              try {
                                await progression.saveDeckEntries(
                                  uid: uid,
                                  deckId: widget.deckId,
                                  entries: _entries,
                                  ownedCardIds:
                                      profile.ownedCardIds.toSet(),
                                );
                                _initialEntries = _copyEntries(_entries);
                                if (context.mounted) {
                                  Navigator.pop(context);
                                }
                              } catch (e) {
                                setState(() => _error = '$e');
                              } finally {
                                if (mounted) {
                                  setState(() => _saving = false);
                                }
                              }
                            },
                          ),
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                _error!,
                                style: const TextStyle(
                                  color: Colors.redAccent,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          const SizedBox(height: 6),
                          Expanded(
                            child: ChromePanel(
                              padding: const EdgeInsets.all(10),
                              child: _filter == _DeckFilter.inDeck &&
                                      ids.isEmpty
                                  ? Center(
                                      child: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              _readOnly
                                                  ? 'This starter deck has no cards listed.'
                                                  : 'No cards in this deck yet — switch to All Cards to add some.',
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                height: 1.4,
                                              ),
                                            ),
                                            if (!_readOnly) ...[
                                              const SizedBox(height: 12),
                                              FilledButton(
                                                onPressed: () => setState(
                                                  () => _filter =
                                                      _DeckFilter
                                                          .collection,
                                                ),
                                                child: const Text(
                                                  'Go to All Cards',
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    )
                                  : LayoutBuilder(
                                      builder: (context, constraints) {
                                        final cols =
                                            constraints.maxWidth >= 900
                                                ? 5
                                                : constraints.maxWidth >=
                                                        600
                                                    ? 4
                                                    : 3;
                                        return CustomScrollView(
                                          slivers: [
                                            for (final section
                                                in sections) ...[
                                              SliverToBoxAdapter(
                                                child: Padding(
                                                  // Match StarCardTile
                                                  // horizontal inset (2).
                                                  padding:
                                                      const EdgeInsets
                                                          .fromLTRB(
                                                    2,
                                                    12,
                                                    2,
                                                    6,
                                                  ),
                                                  child: Text(
                                                    section.label,
                                                    style:
                                                        const TextStyle(
                                                      fontSize: 18,
                                                      fontWeight:
                                                          FontWeight
                                                              .w800,
                                                      letterSpacing:
                                                          0.4,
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
                                                  childAspectRatio:
                                                      0.72,
                                                ),
                                                delegate:
                                                    SliverChildBuilderDelegate(
                                                  (context, index) {
                                                    final id = section
                                                        .ids[index];
                                                    final def = catalog
                                                        .starCards[id];
                                                    final qty =
                                                        _entries[id] ??
                                                            0;
                                                    return StarCardTile(
                                                      name: def?.name ??
                                                          id,
                                                      artPath: catalog
                                                          .artFor(id),
                                                      quantity: qty,
                                                      onTap: () =>
                                                          _openDetail(
                                                        id,
                                                      ),
                                                    );
                                                  },
                                                  childCount:
                                                      section.ids.length,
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
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.deckName,
    required this.count,
    required this.saving,
    required this.readOnly,
    required this.filter,
    required this.showClear,
    required this.onBack,
    required this.onDiscard,
    required this.onFilterChanged,
    required this.onClear,
    required this.onSaveExit,
  });

  final String deckName;
  final int count;
  final bool saving;
  final bool readOnly;
  final _DeckFilter filter;
  final bool showClear;
  final VoidCallback onBack;
  final VoidCallback onDiscard;
  final ValueChanged<_DeckFilter> onFilterChanged;
  final VoidCallback onClear;
  final VoidCallback onSaveExit;

  static const _pillHeight = 30.0;
  static const _pillPad = EdgeInsets.symmetric(horizontal: 10, vertical: 0);
  static const _pillText = TextStyle(fontSize: 12, fontWeight: FontWeight.w600);

  @override
  Widget build(BuildContext context) {
    final pillStyle = ButtonStyle(
      visualDensity: VisualDensity.compact,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      minimumSize: const WidgetStatePropertyAll(Size(0, _pillHeight)),
      fixedSize: const WidgetStatePropertyAll(Size.fromHeight(_pillHeight)),
      padding: const WidgetStatePropertyAll(_pillPad),
      textStyle: const WidgetStatePropertyAll(_pillText),
      shape: const WidgetStatePropertyAll(StadiumBorder()),
    );

    return SizedBox(
      width: double.infinity,
      height: 36,
      child: Row(
        children: [
          IconButton(
            onPressed: onBack,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: const Icon(Icons.arrow_back, size: 22),
          ),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    deckName,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (readOnly) ...[
                  const SizedBox(width: 6),
                  Text(
                    'Read only',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.65),
                    ),
                  ),
                ],
                const SizedBox(width: 6),
                Text(
                  '$count/24',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (showClear)
                  IconButton(
                    tooltip: 'Clear deck',
                    onPressed: onClear,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 28, minHeight: 28),
                    icon: const Icon(Icons.delete_outline, size: 18),
                  ),
              ],
            ),
          ),
          if (!readOnly) ...[
            SegmentedButton<_DeckFilter>(
              style: pillStyle,
              segments: const [
                ButtonSegment(
                  value: _DeckFilter.inDeck,
                  label: Text('Current Deck'),
                ),
                ButtonSegment(
                  value: _DeckFilter.collection,
                  label: Text('All Cards'),
                ),
              ],
              selected: {filter},
              onSelectionChanged: (s) => onFilterChanged(s.first),
              showSelectedIcon: false,
            ),
            const SizedBox(width: 4),
            SizedBox(
              height: _pillHeight,
              child: OutlinedButton(
                onPressed: saving ? null : onDiscard,
                style: pillStyle,
                child: const Text('Discard'),
              ),
            ),
            const SizedBox(width: 4),
            SizedBox(
              height: _pillHeight,
              child: FilledButton(
                onPressed: saving ? null : onSaveExit,
                style: pillStyle,
                child: const Text('Save'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

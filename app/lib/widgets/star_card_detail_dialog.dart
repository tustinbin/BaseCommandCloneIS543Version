import 'package:material_ui/material_ui.dart';

import '../assets/asset_paths.dart';
import '../content/content_catalog.dart';

/// Modal card detail; Add / Remove omitted when [readOnly].
Future<void> showStarCardDetailDialog({
  required BuildContext context,
  required StarCardDef def,
  required String? artPath,
  required int quantity,
  required int deckTotal,
  VoidCallback? onAdd,
  VoidCallback? onRemove,
  bool readOnly = false,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return _StarCardDetailDialog(
        def: def,
        artPath: artPath,
        quantity: quantity,
        deckTotal: deckTotal,
        onAdd: onAdd,
        onRemove: onRemove,
        readOnly: readOnly,
      );
    },
  );
}

/// Shop detail: Owned → Close; Available → Buy (returns true if purchased).
Future<bool> showShopCardDetailDialog({
  required BuildContext context,
  required StarCardDef def,
  required String? artPath,
  required bool owned,
  Future<void> Function()? onBuy,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return _ShopCardDetailDialog(
        def: def,
        artPath: artPath,
        owned: owned,
        onBuy: onBuy,
      );
    },
  );
  return result == true;
}

class _StarCardDetailDialog extends StatefulWidget {
  const _StarCardDetailDialog({
    required this.def,
    required this.artPath,
    required this.quantity,
    required this.deckTotal,
    required this.readOnly,
    this.onAdd,
    this.onRemove,
  });

  final StarCardDef def;
  final String? artPath;
  final int quantity;
  final int deckTotal;
  final VoidCallback? onAdd;
  final VoidCallback? onRemove;
  final bool readOnly;

  @override
  State<_StarCardDetailDialog> createState() => _StarCardDetailDialogState();
}

class _StarCardDetailDialogState extends State<_StarCardDetailDialog> {
  late int _quantity;
  late int _deckTotal;

  @override
  void initState() {
    super.initState();
    _quantity = widget.quantity;
    _deckTotal = widget.deckTotal;
  }

  bool get _canAdd =>
      !widget.readOnly &&
      widget.onAdd != null &&
      _quantity < widget.def.maxCopies &&
      _deckTotal < 24;

  bool get _canRemove =>
      !widget.readOnly && widget.onRemove != null && _quantity > 0;

  @override
  Widget build(BuildContext context) {
    final effect = widget.def.effect.trim().isEmpty
        ? 'No effect text.'
        : widget.def.effect;

    return AlertDialog(
      contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      titlePadding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      title: Row(
        children: [
          Expanded(
            child: Text(
              widget.def.name,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 140,
                child: Image.asset(
                  widget.artPath ?? AssetPaths.emptyStarSlot,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                effect,
                style: const TextStyle(height: 1.35),
              ),
              const SizedBox(height: 16),
              Text(
                'In deck: $_quantity / max ${widget.def.maxCopies}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                'Deck total: $_deckTotal / 24',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: widget.readOnly
          ? [
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ]
          : [
              TextButton(
                onPressed: _canRemove
                    ? () {
                        widget.onRemove!();
                        setState(() {
                          _quantity -= 1;
                          _deckTotal -= 1;
                        });
                      }
                    : null,
                child: const Text('Remove'),
              ),
              FilledButton(
                onPressed: _canAdd
                    ? () {
                        widget.onAdd!();
                        setState(() {
                          _quantity += 1;
                          _deckTotal += 1;
                        });
                      }
                    : null,
                child: const Text('Add'),
              ),
            ],
    );
  }
}

class _ShopCardDetailDialog extends StatefulWidget {
  const _ShopCardDetailDialog({
    required this.def,
    required this.artPath,
    required this.owned,
    this.onBuy,
  });

  final StarCardDef def;
  final String? artPath;
  final bool owned;
  final Future<void> Function()? onBuy;

  @override
  State<_ShopCardDetailDialog> createState() => _ShopCardDetailDialogState();
}

class _ShopCardDetailDialogState extends State<_ShopCardDetailDialog> {
  bool _buying = false;
  String? _error;

  @override
  Widget build(BuildContext context) {
    final effect = widget.def.effect.trim().isEmpty
        ? 'No effect text.'
        : widget.def.effect;
    final price = widget.def.effectiveShopPrice;

    return AlertDialog(
      contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      titlePadding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      title: Row(
        children: [
          Expanded(
            child: Text(
              widget.def.name,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          IconButton(
            onPressed: _buying ? null : () => Navigator.pop(context, false),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 140,
                child: Image.asset(
                  widget.artPath ?? AssetPaths.emptyStarSlot,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                effect,
                style: const TextStyle(height: 1.35),
              ),
              const SizedBox(height: 16),
              Text(
                widget.owned ? 'Owned' : 'Price: $price credits',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: widget.owned
          ? [
              FilledButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Close'),
              ),
            ]
          : [
              FilledButton(
                onPressed: _buying || widget.onBuy == null
                    ? null
                    : () async {
                        setState(() {
                          _buying = true;
                          _error = null;
                        });
                        try {
                          await widget.onBuy!();
                          if (context.mounted) {
                            Navigator.pop(context, true);
                          }
                        } catch (e) {
                          if (mounted) {
                            setState(() {
                              _buying = false;
                              _error = '$e';
                            });
                          }
                        }
                      },
                child: Text(_buying ? 'Buying…' : 'Buy $price'),
              ),
            ],
    );
  }
}

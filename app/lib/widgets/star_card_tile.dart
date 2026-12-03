import 'package:material_ui/material_ui.dart';

import '../assets/asset_paths.dart';

/// Compact star-card grid tile: art, name, optional qty / subtitle.
///
/// Label block height is fixed so art size stays consistent across
/// 1- vs 2-line names and optional price lines.
class StarCardTile extends StatelessWidget {
  const StarCardTile({
    super.key,
    required this.name,
    required this.onTap,
    this.artPath,
    this.quantity,
    this.subtitle,
  });

  final String name;
  final String? artPath;
  final int? quantity;
  final String? subtitle;
  final VoidCallback onTap;

  static const _labelHeight = 36.0;

  @override
  Widget build(BuildContext context) {
    final title = quantity != null && quantity! > 0
        ? '$name  x$quantity'
        : name;
    final hasSubtitle = subtitle != null && subtitle!.isNotEmpty;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: Column(
          children: [
            Expanded(
              child: Image.asset(
                artPath ?? AssetPaths.emptyStarSlot,
                fit: BoxFit.contain,
                // Left-align so category headers can match the art edge.
                alignment: Alignment.bottomLeft,
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: _labelHeight,
              child: hasSubtitle
                  ? Column(
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            height: 1.15,
                          ),
                        ),
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            height: 1.15,
                            color: Colors.white.withValues(alpha: 0.75),
                          ),
                        ),
                      ],
                    )
                  : Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

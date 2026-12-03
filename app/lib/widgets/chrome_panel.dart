import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class ChromePanel extends StatelessWidget {
  const ChromePanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.emphasized = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  /// Stronger border / slight tint (e.g. active deck row).
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: emphasized
            ? Color.lerp(AppTheme.panel, Colors.white, 0.06)
            : AppTheme.panel,
        border: Border.all(
          color: emphasized
              ? const Color(0x99FFFFFF)
              : const Color(0x33FFFFFF),
          width: emphasized ? 1.5 : 1,
        ),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

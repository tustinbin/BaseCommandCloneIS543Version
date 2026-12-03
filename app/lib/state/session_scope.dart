import 'package:material_ui/material_ui.dart';

import '../services/progression_service.dart';

class SessionScope extends InheritedWidget {
  const SessionScope({
    super.key,
    required this.progression,
    required super.child,
  });

  final ProgressionService progression;

  static ProgressionService of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SessionScope>();
    assert(scope != null, 'SessionScope not found');
    return scope!.progression;
  }

  @override
  bool updateShouldNotify(SessionScope oldWidget) =>
      progression != oldWidget.progression;
}

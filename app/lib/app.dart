import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'router.dart';
import 'screens/access_screen.dart';
import 'screens/hub_screen.dart';
import 'state/session_scope.dart';
import 'theme/app_theme.dart';

class BaseCommandApp extends StatelessWidget {
  const BaseCommandApp({super.key});

  @override
  Widget build(BuildContext context) {
    final progression = SessionScope.of(context);
    return MaterialApp(
      title: 'Base Command',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: StreamBuilder<User?>(
        stream: progression.authStateChanges(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (snap.data == null) return const AccessScreen();
          return const HubScreen();
        },
      ),
      onGenerateRoute: onGenerateAppRoute,
    );
  }
}

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'assets/art_lookup.dart';
import 'content/content_catalog.dart';
import 'firebase_options.dart';
import 'services/progression_service.dart';
import 'state/session_scope.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  final firebaseOptions = DefaultFirebaseOptions.currentPlatform;
  if (firebaseOptions.apiKey.isEmpty) {
    throw StateError(
      'Missing FIREBASE_ANDROID_API_KEY.\n'
      'Copy app/dart_defines.example.json → app/dart_defines.json, paste your '
      'Android API key, then run:\n'
      '  flutter run --dart-define-from-file=dart_defines.json',
    );
  }
  await Firebase.initializeApp(options: firebaseOptions);
  await ContentCatalog.load();
  await ArtLookup.load();

  runApp(
    SessionScope(
      progression: ProgressionService(),
      child: const BaseCommandApp(),
    ),
  );
}

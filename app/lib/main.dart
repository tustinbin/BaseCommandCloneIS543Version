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

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await ContentCatalog.load();
  await ArtLookup.load();

  runApp(
    SessionScope(
      progression: ProgressionService(),
      child: const BaseCommandApp(),
    ),
  );
}

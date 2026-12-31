import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/launch/launch_providers.dart';
import 'core/providers/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Gabarito',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  final (prefs, fromTap) = await (
    SharedPreferences.getInstance(),
    launchedFromTap(),
  ).wait;

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        launchControllerProvider.overrideWith(() => LaunchController(fromTap)),
      ],
      child: const App(),
    ),
  );
}

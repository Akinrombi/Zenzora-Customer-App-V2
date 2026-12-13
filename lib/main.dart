import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app.dart';

// Supabase publishable keys are designed for use in client applications.
// Database access remains protected by the project's Row Level Security policies.
const supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://glkutdkwbrjpiuqcmgwe.supabase.co',
);
const supabaseKey = String.fromEnvironment(
  'SUPABASE_ANON_KEY',
  defaultValue: 'sb_publishable_lQkN8HQP2Tm3tPiDYJbrNw_ydO7bqXU',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var backendReady = false;

  try {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabaseKey,
    );
    backendReady = true;
  } catch (error, stackTrace) {
    debugPrint('Supabase startup failed; opening connection-help mode: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  runApp(ZenzoraApp(backendReady: backendReady));
}

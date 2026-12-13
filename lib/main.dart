import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app.dart';

const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseKey = String.fromEnvironment('SUPABASE_ANON_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var backendReady = false;

  // Remote services must never prevent the first screen from appearing.
  if (supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty) {
    try {
      await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
      backendReady = true;
    } catch (error, stackTrace) {
      debugPrint('Supabase startup failed; opening offline mode: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  runApp(ZenzoraApp(backendReady: backendReady));
}

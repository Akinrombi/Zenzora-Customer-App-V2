import 'package:flutter/material.dart';
import 'features/auth/auth_gate.dart';
import 'theme/zenzora_theme.dart';

class ZenzoraApp extends StatelessWidget {
  const ZenzoraApp({super.key, required this.backendReady});
  final bool backendReady;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Zenzora',
    debugShowCheckedModeBanner: false,
    theme: ZenzoraTheme.light,
    home: AuthGate(backendReady: backendReady),
  );
}

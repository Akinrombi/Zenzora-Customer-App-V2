import 'package:flutter/material.dart';
import 'features/auth/auth_gate.dart';

class ZenzoraApp extends StatelessWidget {
  const ZenzoraApp({super.key, required this.backendReady});
  final bool backendReady;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Zenzora',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF087F5B)),
      scaffoldBackgroundColor: const Color(0xFFF8FAF9),
    ),
    home: AuthGate(backendReady: backendReady),
  );
}

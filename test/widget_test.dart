import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import 'package:zenzora_customer/app.dart';

void main() {
  testWidgets('app renders safely when backend is not configured', (tester) async {
    await tester.pumpWidget(ZenzoraApp(backendReady: false, errorState: ValueNotifier<String?>(null)));
    expect(find.text('Good food. Easy living.'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Continue with Google'), findsNothing);
    expect(find.text('New to Zenzora? Create account'), findsOneWidget);
  });
}

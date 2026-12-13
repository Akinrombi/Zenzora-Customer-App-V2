import 'package:flutter_test/flutter_test.dart';
import 'package:zenzora_customer/app.dart';

void main() {
  testWidgets('app renders safely when backend is not configured', (tester) async {
    await tester.pumpWidget(const ZenzoraApp(backendReady: false));
    expect(find.text('Good food. Easy living.'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });
}

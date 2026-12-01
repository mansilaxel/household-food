import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  testWidgets('renders the Flourish sign-in screen when signed out', (
    tester,
  ) async {
    usePhoneViewport(tester);
    await tester.pumpWidget(buildTestApp(authRepo: FakeAuthRepository()));
    await tester.pumpAndSettle();

    expect(find.text('Flourish'), findsOneWidget);
    expect(find.text('Sign in'), findsWidgets);
    expect(find.text('Create account'), findsWidgets);
    expect(find.text('Server: http://localhost:8080'), findsOneWidget);
  });
}

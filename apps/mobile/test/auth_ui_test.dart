import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:household_food/core/network/api_exception.dart';
import 'package:household_food/features/auth/domain/auth_models.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

void main() {
  testWidgets('shows splash while restoring session then transitions to auth', (
    tester,
  ) async {
    final completer = Completer<AuthSession?>();
    final authRepo = FakeAuthRepository(restoreCompleter: completer);

    await tester.pumpWidget(buildTestApp(authRepo: authRepo));
    await tester.pump();

    expect(find.text('Flourish'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    completer.complete(null);
    await tester.pumpAndSettle();

    expect(find.text('Sign in'), findsWidgets);
    expect(find.text('Reset password with recovery code'), findsOneWidget);
  });

  testWidgets('shows startup error and recovers on Retry', (tester) async {
    usePhoneViewport(tester);
    final authRepo = FakeAuthRepository(failRestore: true);

    await tester.pumpWidget(buildTestApp(authRepo: authRepo));
    await tester.pumpAndSettle();

    expect(find.text('Could not start the app.'), findsOneWidget);

    authRepo.failRestore = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Flourish'), findsOneWidget);
    expect(find.text('Sign in'), findsWidgets);
  });

  testWidgets('validates sign-in inputs, surfaces API error, then signs in', (
    tester,
  ) async {
    usePhoneViewport(tester);
    final authRepo = FakeAuthRepository(
      loginError: const ApiException(
        code: 'invalid_credentials',
        message: 'Email or password is incorrect.',
        statusCode: 401,
      ),
    );

    await tester.pumpWidget(buildTestApp(authRepo: authRepo));
    await tester.pumpAndSettle();

    // Empty submit triggers validation errors.
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(
      find.text('Password must be at least 12 characters.'),
      findsOneWidget,
    );

    // Valid format with bad credentials shows API error card.
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'axel@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'wrong password 123',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Email or password is incorrect.'), findsOneWidget);

    // Clear error and sign in succeeds -> Onboarding screen when 0 households.
    authRepo.loginError = null;
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Set up your home'), findsOneWidget);
    expect(find.text('Create household'), findsOneWidget);
  });

  testWidgets('switches to create account mode and registers', (tester) async {
    usePhoneViewport(tester);
    final authRepo = FakeAuthRepository();

    await tester.pumpWidget(buildTestApp(authRepo: authRepo));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextFormField, 'Display name'), findsOneWidget);
    expect(find.text('Reset password with recovery code'), findsNothing);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Display name'),
      'Chef Axel',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'chef@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'correct horse battery staple',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();

    expect(find.text('Set up your home'), findsOneWidget);
    expect(find.text('Chef Axel'), findsOneWidget);
  });

  testWidgets('password reset bottom sheet handles error and success', (
    tester,
  ) async {
    final authRepo = FakeAuthRepository(
      recoverError: const ApiException(
        code: 'invalid_recovery_credentials',
        message: 'Email or recovery code is invalid.',
        statusCode: 401,
      ),
    );

    await tester.pumpWidget(buildTestApp(authRepo: authRepo));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Reset password with recovery code'));
    await tester.pumpAndSettle();

    expect(find.text('Reset password'), findsWidgets);

    final sheetFields = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(sheetFields.at(0), 'axel@example.com');
    await tester.enterText(sheetFields.at(1), 'AAAA-BBBB-CCCC-DDDD');
    await tester.enterText(sheetFields.at(2), 'new strong password 99');

    await tester.tap(find.widgetWithText(FilledButton, 'Reset password'));
    await tester.pumpAndSettle();
    expect(find.text('Email or recovery code is invalid.'), findsOneWidget);

    // Succeed on retry.
    authRepo.recoverError = null;
    await tester.tap(find.widgetWithText(FilledButton, 'Reset password'));
    await tester.pumpAndSettle();

    expect(authRepo.lastRecoveredCode, 'AAAA-BBBB-CCCC-DDDD');
    expect(
      find.text('Password reset. Sign in with your new password.'),
      findsOneWidget,
    );
  });

  testWidgets('Account screen generates recovery codes and signs out', (
    tester,
  ) async {
    usePhoneViewport(tester);
    final authRepo = FakeAuthRepository(initialSession: testSession);

    await tester.pumpWidget(buildTestApp(authRepo: authRepo));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Account & Security'));
    await tester.pumpAndSettle();

    expect(find.text('Account & Security'), findsOneWidget);
    expect(find.text('axel@example.com'), findsOneWidget);

    await tester.tap(find.text('Generate recovery codes'));
    await tester.pumpAndSettle();

    expect(find.text('AAAA-BBBB-CCCC-DDDD'), findsOneWidget);
    expect(find.text('Copy all codes'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Sign out'), 200);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();

    expect(authRepo.loggedOut, isTrue);
    expect(find.text('Sign in'), findsWidgets);
  });
}

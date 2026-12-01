import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:household_food/features/auth/domain/auth_models.dart';
import 'package:household_food/features/household/domain/household_models.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

void main() {
  testWidgets(
    'shows localized network error, loading spinner on Retry, and recovers',
    (tester) async {
      usePhoneViewport(tester);
      final householdRepo = FakeHouseholdRepository(failList: true);

      await tester.pumpWidget(
        buildTestApp(
          authRepo: FakeAuthRepository(initialSession: testSession),
          householdRepo: householdRepo,
          initialLocaleCode: 'nl',
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Kan de server niet bereiken. Controleer je verbinding.'),
        findsOneWidget,
      );

      final retryCompleter = Completer<List<Household>>();
      householdRepo
        ..failList = false
        ..listCompleter = retryCompleter;

      await tester.tap(find.text('Opnieuw proberen'));
      await tester.pump();

      // Tapping Retry immediately shows loading feedback.
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      retryCompleter.complete(const []);
      await tester.pumpAndSettle();

      expect(find.text('Stel je huishouden in'), findsOneWidget);
    },
  );

  testWidgets(
    'creates a household from onboarding, lands directly in Recipes, and joins/switches via settings',
    (tester) async {
      usePhoneViewport(tester);
      final householdRepo = FakeHouseholdRepository();

      await tester.pumpWidget(
        buildTestApp(
          authRepo: FakeAuthRepository(initialSession: testSession),
          householdRepo: householdRepo,
        ),
      );
      await tester.pumpAndSettle();

      // Create household from onboarding (including empty validation).
      await tester.tap(find.text('Create household'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.widgetWithText(FilledButton, 'Create household'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('This field cannot be empty.'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'Our Kitchen');
      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.widgetWithText(FilledButton, 'Create household'),
        ),
      );
      await tester.pumpAndSettle();

      // Lands directly in Recipes with clean AppBar (no household list/subtitle).
      expect(find.text('Recipes'), findsOneWidget);
      expect(find.byTooltip('Household'), findsOneWidget);
      expect(find.byTooltip('Settings'), findsOneWidget);
      expect(householdRepo.households.first.timezone, 'Europe/Brussels');

      // Open Household -> Switch or add household -> Join with invite.
      await tester.tap(find.byTooltip('Household'));
      await tester.pumpAndSettle();

      expect(find.text('Our Kitchen'), findsOneWidget);
      expect(find.text('Owner · Plan only'), findsOneWidget);
      await tester.tap(find.text('Switch or add household'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Join with invite'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextFormField),
        'flourish://invite/abc123token',
      );
      await tester.tap(find.text('Join household'));
      await tester.pumpAndSettle();

      expect(householdRepo.lastAcceptedToken, 'abc123token');
      // Newly joined household becomes active immediately.
      expect(find.text('Shared Kitchen'), findsOneWidget);
      expect(find.text('Member · Cook mode'), findsOneWidget);

      // Switch back to Our Kitchen via Household switcher sheet.
      await tester.tap(find.text('Switch or add household'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Our Kitchen'));
      await tester.pumpAndSettle();
      expect(find.text('Our Kitchen'), findsOneWidget);
    },
  );

  testWidgets(
    'owner lands directly in Recipes and manages members, invites, and settings in Household & Settings',
    (tester) async {
      usePhoneViewport(tester);
      const householdId = '00000000-0000-0000-0000-000000000001';
      final householdRepo = FakeHouseholdRepository(
        households: const [
          Household(
            id: householdId,
            name: 'Home',
            timezone: 'UTC',
            trackingMode: 'plan_only',
            allowMemberInvites: false,
            role: 'owner',
            createdAt: '2026-11-30T22:00:00Z',
          ),
        ],
        membersByHousehold: {
          householdId: [
            HouseholdMember(
              userId: testSession.user.id,
              email: testSession.user.email,
              displayName: 'Axel',
              role: 'owner',
              joinedAt: '2026-11-30T22:00:00Z',
            ),
            const HouseholdMember(
              userId: '00000000-0000-0000-0000-000000000020',
              email: 'sam@example.com',
              displayName: 'Sam',
              role: 'member',
              joinedAt: '2026-11-30T22:05:00Z',
            ),
          ],
        },
      );

      await tester.pumpWidget(
        buildTestApp(
          authRepo: FakeAuthRepository(initialSession: testSession),
          householdRepo: householdRepo,
        ),
      );
      await tester.pumpAndSettle();

      // Lands directly on Recipes, not a household list.
      expect(find.text('Recipes'), findsOneWidget);

      // Open Household menu.
      await tester.tap(find.byTooltip('Household'));
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsOneWidget);

      // Members: change Sam from member -> restricted.
      await tester.tap(find.text('Members'));
      await tester.pumpAndSettle();
      expect(find.text('Sam'), findsOneWidget);
      expect(find.text('Member · sam@example.com'), findsOneWidget);

      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make restricted'));
      await tester.pumpAndSettle();

      expect(find.text('Restricted · sam@example.com'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      // Invites: create invite, see one-time link, then revoke pending.
      await tester.tap(find.text('Invites'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Invite member'));
      await tester.pumpAndSettle();

      expect(find.textContaining('flourish://invite/'), findsOneWidget);
      expect(find.text('Pending invitations (1)'), findsOneWidget);

      await tester.tap(find.byTooltip('Revoke'));
      await tester.pumpAndSettle();
      expect(find.text('Pending invitations (0)'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      // Household settings: update name, pick timezone, tracking mode, and allow_member_invites.
      await tester.tap(find.text('Household settings'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Household name'),
        'Flourish Home',
      );
      await tester.tap(find.text('Timezone'));
      await tester.pumpAndSettle();
      expect(find.text('Household timezone'), findsOneWidget);
      expect(find.text('Device timezone'), findsOneWidget);
      await tester.tap(find.text('Europe/London'));
      await tester.pumpAndSettle();
      expect(find.text('Europe/London'), findsOneWidget);

      await tester.tap(find.text('Cook'));
      await tester.tap(find.text('Allow members to invite'));
      await tester.tap(find.text('Save settings'));
      await tester.pumpAndSettle();

      expect(find.text('Household settings saved'), findsOneWidget);
      expect(householdRepo.households.first.timezone, 'Europe/London');

      // Back to Household & Settings reflects updated name & mode.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Flourish Home'), findsOneWidget);
      expect(find.text('Owner · Cook mode'), findsOneWidget);
    },
  );

  testWidgets('restricted member sees read-only views and can leave', (
    tester,
  ) async {
    usePhoneViewport(tester);
    const householdId = '00000000-0000-0000-0000-000000000002';
    final householdRepo = FakeHouseholdRepository(
      households: const [
        Household(
          id: householdId,
          name: 'Roommates',
          timezone: 'UTC',
          trackingMode: 'plan_only',
          allowMemberInvites: false,
          role: 'restricted',
          createdAt: '2026-11-30T22:00:00Z',
        ),
      ],
      membersByHousehold: {
        householdId: [
          const HouseholdMember(
            userId: '00000000-0000-0000-0000-000000000099',
            email: 'owner@example.com',
            displayName: 'Owner',
            role: 'owner',
            joinedAt: '2026-11-30T22:00:00Z',
          ),
          HouseholdMember(
            userId: testSession.user.id,
            email: testSession.user.email,
            displayName: 'Axel',
            role: 'restricted',
            joinedAt: '2026-11-30T22:05:00Z',
          ),
        ],
      },
    );

    await tester.pumpWidget(
      buildTestApp(
        authRepo: FakeAuthRepository(initialSession: testSession),
        householdRepo: householdRepo,
      ),
    );
    await tester.pumpAndSettle();

    // Open Household menu directly from MainShell.
    await tester.tap(find.byTooltip('Household'));
    await tester.pumpAndSettle();

    // Invites blocked for restricted member.
    await tester.tap(find.text('Invites'));
    await tester.pumpAndSettle();
    expect(
      find.text('Only the household owner can invite people.'),
      findsOneWidget,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Household settings read-only.
    await tester.tap(find.text('Household settings'));
    await tester.pumpAndSettle();
    expect(
      find.text('Only the household owner can change settings.'),
      findsOneWidget,
    );
    expect(find.text('Save settings'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Members: leave household -> returns to onboarding.
    await tester.tap(find.text('Members'));
    await tester.pumpAndSettle();
    expect(find.byType(PopupMenuButton<String>), findsNothing);

    await tester.tap(find.text('Leave household'));
    await tester.pumpAndSettle();

    expect(householdRepo.leftHousehold, isTrue);
    expect(find.text('Set up your home'), findsOneWidget);
  });

  testWidgets('automatically refreshes expired access token on 401', (
    tester,
  ) async {
    usePhoneViewport(tester);
    final expiredSession = AuthSession(
      user: testSession.user,
      accessToken: 'expired-access-token',
      refreshToken: testSession.refreshToken,
      refreshExpiresAt: testSession.refreshExpiresAt,
    );
    final authRepo = FakeAuthRepository(initialSession: expiredSession);
    final householdRepo = FakeHouseholdRepository(
      households: const [
        Household(
          id: '00000000-0000-0000-0000-000000000001',
          name: 'Home',
          timezone: 'UTC',
          trackingMode: 'plan_only',
          allowMemberInvites: false,
          role: 'owner',
          createdAt: '2026-11-30T22:00:00Z',
        ),
      ],
    );

    await tester.pumpWidget(
      buildTestApp(authRepo: authRepo, householdRepo: householdRepo),
    );
    await tester.pumpAndSettle();

    expect(authRepo.refreshCount, 1);
    expect(find.text('Recipes'), findsOneWidget);
  });
}

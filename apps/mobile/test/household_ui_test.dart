import 'package:flutter_test/flutter_test.dart';
import 'package:household_food/features/household/domain/household_models.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

void main() {
  testWidgets('handles household load error and recovers on Retry', (
    tester,
  ) async {
    usePhoneViewport(tester);
    final householdRepo = FakeHouseholdRepository(failList: true);

    await tester.pumpWidget(
      buildTestApp(
        authRepo: FakeAuthRepository(initialSession: testSession),
        householdRepo: householdRepo,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Could not reach API'), findsOneWidget);

    householdRepo.failList = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('No household yet'), findsOneWidget);
  });

  testWidgets('creates a household and joins another via invite link', (
    tester,
  ) async {
    final householdRepo = FakeHouseholdRepository();

    await tester.pumpWidget(
      buildTestApp(
        authRepo: FakeAuthRepository(initialSession: testSession),
        householdRepo: householdRepo,
      ),
    );
    await tester.pumpAndSettle();

    // Create household via bottom sheet (including empty validation).
    await tester.tap(find.text('New household'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create household'));
    await tester.pumpAndSettle();
    expect(find.text('This field cannot be empty.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'Our Kitchen');
    await tester.tap(find.text('Create household'));
    await tester.pumpAndSettle();

    expect(find.text('Our Kitchen'), findsOneWidget);
    expect(find.text('Owner · Plan only'), findsOneWidget);
    expect(householdRepo.households.first.timezone, 'Europe/Brussels');

    // Join household via invite sheet.
    await tester.tap(find.byTooltip('Join with invite'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField),
      'flourish://invite/abc123token',
    );
    await tester.tap(find.text('Join household'));
    await tester.pumpAndSettle();

    expect(householdRepo.lastAcceptedToken, 'abc123token');
    expect(find.text('Shared Kitchen'), findsOneWidget);
    expect(find.text('Member · Cook mode'), findsOneWidget);
  });

  testWidgets('owner manages members, invites, and settings in detail view', (
    tester,
  ) async {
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

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();

    // Members tab: change Sam from member -> restricted.
    await tester.tap(find.text('Members'));
    await tester.pumpAndSettle();
    expect(find.text('Sam'), findsOneWidget);
    expect(find.text('Member · sam@example.com'), findsOneWidget);

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make restricted'));
    await tester.pumpAndSettle();

    expect(find.text('Restricted · sam@example.com'), findsOneWidget);

    // Invites tab: create invite, see one-time link, then revoke pending.
    await tester.tap(find.text('Invites'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Invite member'));
    await tester.pumpAndSettle();

    expect(find.textContaining('flourish://invite/'), findsOneWidget);
    expect(find.text('Pending invitations (1)'), findsOneWidget);

    await tester.tap(find.byTooltip('Revoke'));
    await tester.pumpAndSettle();
    expect(find.text('Pending invitations (0)'), findsOneWidget);

    // Settings tab: update name, pick timezone via picker, tracking mode, and allow_member_invites.
    await tester.tap(find.text('Settings'));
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

    // Back to list reflects updated name & mode.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Flourish Home'), findsOneWidget);
    expect(find.text('Owner · Cook mode'), findsOneWidget);
  });

  testWidgets('restricted member sees read-only views and can leave', (
    tester,
  ) async {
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

    await tester.tap(find.text('Roommates'));
    await tester.pumpAndSettle();

    // Invites tab blocked for restricted member.
    await tester.tap(find.text('Invites'));
    await tester.pumpAndSettle();
    expect(
      find.text('Only the household owner can invite people.'),
      findsOneWidget,
    );

    // Settings tab read-only.
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(
      find.text('Only the household owner can change settings.'),
      findsOneWidget,
    );
    expect(find.text('Save settings'), findsNothing);

    // Members tab: leave household.
    await tester.tap(find.text('Members'));
    await tester.pumpAndSettle();
    expect(find.byType(PopupMenuButton<String>), findsNothing);

    await tester.tap(find.text('Leave household'));
    await tester.pumpAndSettle();

    expect(householdRepo.leftHousehold, isTrue);
    expect(find.text('No household yet'), findsOneWidget);
  });
}
